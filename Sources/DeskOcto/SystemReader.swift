import Darwin
import Foundation
import IOKit.ps
import SystemConfiguration

/// 讀取系統資訊的介面。測試時換成假的讀取器，就不必真的把 Mac 操到滿載。
/// 回傳 nil 代表讀取失敗。
protocol SystemReading {
    func cpuTicks() -> CPUTicks?
    func memory() -> MemoryInfo?
    func disk() -> DiskInfo?
    func battery() -> BatteryInfo?
    func temperatures() -> TemperatureInfo?
    func network() -> NetworkInfo?
}

/// 真正向 macOS 讀取的實作。只讀不寫，也不連網路。
struct MacSystemReader: SystemReading {
    /// mach_host_self() 每呼叫一次就多佔一個系統資源，所以只取一次重複使用。
    private static let host = mach_host_self()

    func cpuTicks() -> CPUTicks? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(Self.host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let t = info.cpu_ticks   // 順序固定：使用者、系統、閒置、nice
        return CPUTicks(user: t.0, system: t.1, idle: t.2, nice: t.3)
    }

    func memory() -> MemoryInfo? {
        var vm = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &vm) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(Self.host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let page = UInt64(vm_kernel_page_size)
        let app = vm.internal_page_count > vm.purgeable_count ? vm.internal_page_count - vm.purgeable_count : 0
        return MemoryInfo(total: ProcessInfo.processInfo.physicalMemory, app: UInt64(app) * page,
                          wired: UInt64(vm.wire_count) * page, compressed: UInt64(vm.compressor_page_count) * page,
                          pressure: memoryPressure())
    }

    /// 系統回報的是「還可用的百分比」，反過來就是壓力。Apple 沒有正式公布定義，屬於近似值。
    private func memoryPressure() -> Double? {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_level", &level, &size, nil, 0) == 0 else { return nil }
        return min(100, max(0, 100 - Double(level)))
    }

    func disk() -> DiskInfo? {
        // 每次都建立新的 URL，避免拿到快取的舊數字
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let v = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys),
              let total = v.volumeTotalCapacity, total > 0,
              let free = v.volumeAvailableCapacityForImportantUsage, free > 0 else { return nil }
        return DiskInfo(total: UInt64(total), available: UInt64(free))
    }

    // MARK: 電池

    func battery() -> BatteryInfo? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        return Self.battery(from: list.compactMap {
            IOPSGetPowerSourceDescription(blob, $0)?.takeUnretainedValue() as? [String: Any]
        })
    }

    static func battery(from sources: [[String: Any]]) -> BatteryInfo? {
        guard let s = sources.first(where: { $0[kIOPSTypeKey] as? String == kIOPSInternalBatteryType }) else {
            return .notInstalled
        }
        guard let now = s[kIOPSCurrentCapacityKey] as? Int, let max = s[kIOPSMaxCapacityKey] as? Int, max > 0 else { return nil }
        let state: BatteryInfo.State
        if s[kIOPSIsChargingKey] as? Bool == true {
            state = .charging
        } else {
            state = s[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue ? .pluggedIn : .onBattery
        }
        return .installed(percent: Int((Double(now) / Double(max) * 100).rounded()), state: state)
    }

    // MARK: 溫度

    /// CPU 的感測器，依序採用第一個讀得到的：晶片內部、CPU 旁的電路板。
    private static let cpuSensors = ["TCXC", "TC0P"]

    func temperatures() -> TemperatureInfo? {
        guard let smc = SMC.shared else { return nil }
        // SMC 的 0 號風扇在左、1 號在右；Th1H、Th2H 是左右散熱片的溫度
        return TemperatureInfo(cpu: Self.cpuTemperature(Self.cpuSensors.lazy.map(smc.read)),
                               fans: Self.fans(count: smc.read("FNum"), left: smc.read("Th1H"), right: smc.read("Th2H")))
    }

    static func cpuTemperature(_ sensors: some Sequence<SMC.Result>) -> Double? {
        for case let v? in sensors.lazy.map(celsius) { return v }
        return nil
    }

    static func fans(count: SMC.Result, left: SMC.Result, right: SMC.Result) -> FanInfo? {
        switch count {
        case .failed: return nil
        case .missing: return .unsupported
        case .value(let n) where n < 2: return .unsupported
        case .value: break
        }
        if left == .missing || right == .missing { return .unsupported }
        let l = celsius(left), r = celsius(right)
        return l == nil && r == nil ? nil : .installed(left: l, right: r)
    }

    /// 感測器故障時會回報 -127 之類的數字，不當成溫度。
    private static func celsius(_ r: SMC.Result) -> Double? {
        guard case .value(let v) = r, v > 0, v < 130 else { return nil }
        return v
    }

    // MARK: 網路

    func network() -> NetworkInfo? {
        guard let store = SCDynamicStoreCreate(nil, "DeskOcto" as CFString, nil, nil) else { return nil }
        let primary = ["IPv4", "IPv6"].lazy.compactMap { family -> String? in
            let global = SCDynamicStoreCopyValue(store, "State:/Network/Global/\(family)" as CFString) as? [String: Any]
            return global?["PrimaryInterface"] as? String
        }.first
        return Self.network(primary: primary, type: primary.flatMap(Self.interfaceType))
    }

    static func network(primary: String?, type: String?) -> NetworkInfo? {
        guard let name = primary else { return .disconnected }
        guard let d = details(of: name) else { return nil }
        return .connected(NetworkLink(interface: name, kind: kind(interface: name, type: type),
                                      ip: d.ip, received: d.received, sent: d.sent))
    }

    static func kind(interface: String, type: String?) -> NetworkLink.Kind {
        if type == kSCNetworkInterfaceTypeIEEE80211 as String { return .wifi }
        if type == kSCNetworkInterfaceTypeEthernet as String { return .ethernet }
        if ["utun", "ipsec", "ppp"].contains(where: interface.hasPrefix) { return .vpn }
        return .other
    }

    private static func interfaceType(_ name: String) -> String? {
        let all = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? []
        return all.first { SCNetworkInterfaceGetBSDName($0) as String? == name }
            .flatMap { SCNetworkInterfaceGetInterfaceType($0) as String? }
    }

    /// 本地 IP（優先用 IPv4）和累計收發量。
    private static func details(of name: String) -> (ip: String?, received: UInt64, sent: UInt64)? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0 else { return nil }
        defer { freeifaddrs(head) }
        var v4: String?, v6: String?, counters: (UInt64, UInt64)?
        for p in sequence(first: head, next: { $0?.pointee.ifa_next }).prefix(while: { $0 != nil }) {
            guard let a = p?.pointee, String(cString: a.ifa_name) == name, let addr = a.ifa_addr else { continue }
            switch Int32(addr.pointee.sa_family) {
            case AF_LINK:
                if let d = a.ifa_data?.assumingMemoryBound(to: if_data.self).pointee {
                    counters = (UInt64(d.ifi_ibytes), UInt64(d.ifi_obytes))
                }
            case AF_INET: v4 = v4 ?? text(addr)
            case AF_INET6: v6 = v6 ?? text(addr)
            default: break
            }
        }
        guard let c = counters else { return nil }
        return (v4 ?? v6, c.0, c.1)
    }

    private static func text(_ addr: UnsafeMutablePointer<sockaddr>) -> String? {
        var buf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        guard getnameinfo(addr, socklen_t(addr.pointee.sa_len), &buf, socklen_t(buf.count), nil, 0, NI_NUMERICHOST) == 0 else { return nil }
        return String(cString: buf)
    }
}
