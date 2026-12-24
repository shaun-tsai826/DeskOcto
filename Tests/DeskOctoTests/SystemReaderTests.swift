import Foundation
import IOKit.ps
import Testing
@testable import DeskOcto

@Suite struct SystemReaderTests {
    private let reader = MacSystemReader()

    // MARK: 真的讀這台 Mac，確認數值在合理範圍

    @Test("2.1 讀得到 CPU 計數") func cpu() throws {
        let t = try #require(reader.cpuTicks())
        #expect(t.idle > 0)
    }

    @Test("3.1 讀得到記憶體，各項加起來不超過總量") func memory() throws {
        let m = try #require(reader.memory())
        #expect(m.total == ProcessInfo.processInfo.physicalMemory)
        #expect(m.app > 0 && m.wired > 0)
        #expect(m.app + m.wired + m.compressed <= m.total)
        let p = try #require(m.pressure)
        #expect((0...100).contains(p))
    }

    @Test("4.1 讀得到開機磁碟") func disk() throws {
        let d = try #require(reader.disk())
        #expect(d.total > 0)
        #expect(d.available > 0 && d.available < d.total)
    }

    @Test("5 電池讀取不會失敗，有沒有電池都可以") func battery() {
        #expect(reader.battery() != nil)
    }

    @Test("6.1 已連線時有介面名稱") func network() throws {
        if case .connected(let l) = try #require(reader.network()) { #expect(!l.interface.isEmpty) }
    }

    // MARK: 用假資料測各種電池狀況

    private func source(_ now: Int, max: Int = 100, charging: Bool = false, power: String = kIOPSBatteryPowerValue,
                        type: String = kIOPSInternalBatteryType) -> [String: Any] {
        [kIOPSTypeKey: type, kIOPSCurrentCapacityKey: now, kIOPSMaxCapacityKey: max,
         kIOPSIsChargingKey: charging, kIOPSPowerSourceStateKey: power]
    }

    @Test("5.2 沒有電池，或只有不斷電系統，都是未安裝") func noBattery() {
        #expect(MacSystemReader.battery(from: []) == .notInstalled)
        #expect(MacSystemReader.battery(from: [source(80, type: kIOPSUPSType)]) == .notInstalled)
    }

    @Test("5.1 充電中、使用電池、已接電源") func batteryStates() {
        #expect(MacSystemReader.battery(from: [source(80, charging: true, power: kIOPSACPowerValue)]) == .installed(percent: 80, state: .charging))
        #expect(MacSystemReader.battery(from: [source(55)]) == .installed(percent: 55, state: .onBattery))
        #expect(MacSystemReader.battery(from: [source(100, power: kIOPSACPowerValue)]) == .installed(percent: 100, state: .pluggedIn))
        #expect(MacSystemReader.battery(from: [source(2_500, max: 5_000)]) == .installed(percent: 50, state: .onBattery))
    }

    @Test("1.6 電池資料不完整時是讀取失敗，不是未安裝") func brokenBattery() {
        #expect(MacSystemReader.battery(from: [[kIOPSTypeKey: kIOPSInternalBatteryType]]) == nil)
        #expect(MacSystemReader.battery(from: [source(50, max: 0)]) == nil)
    }

    // MARK: 溫度

    @Test("12.1 真的讀這台 Mac：有支援時溫度在合理範圍") func realFans() throws {
        let t = try #require(reader.temperatures())
        if let cpu = t.cpu { #expect((10.0..<120).contains(cpu)) }
        if case .installed(let l, let r) = try #require(t.fans) {
            for t in [l, r].compactMap({ $0 }) { #expect((1..<130).contains(t)) }
        }
    }

    @Test("12.3 感測器回報 -127 或讀取失敗，不當成溫度") func brokenSensors() {
        #expect(MacSystemReader.fans(count: .value(2), left: .value(55), right: .value(-127)) == .installed(left: 55, right: nil))
        #expect(MacSystemReader.fans(count: .value(2), left: .failed, right: .value(60)) == .installed(left: nil, right: 60))
        #expect(MacSystemReader.fans(count: .value(2), left: .failed, right: .failed) == nil)
        #expect(MacSystemReader.fans(count: .failed, left: .value(55), right: .value(60)) == nil)
    }

    @Test("12.5 CPU 溫度採用第一個讀得到的感測器") func cpuTemperature() {
        #expect(MacSystemReader.firstTemperature([.value(82), .value(67)]) == 82)
        #expect(MacSystemReader.firstTemperature([.missing, .value(67)]) == 67)
        #expect(MacSystemReader.firstTemperature([.value(-127), .failed]) == nil)
    }

    @Test("12.4 沒有風扇、只有一顆，或沒有感測器，都是不支援") func unsupportedFans() {
        #expect(MacSystemReader.fans(count: .value(0), left: .missing, right: .missing) == .unsupported)
        #expect(MacSystemReader.fans(count: .value(1), left: .value(55), right: .value(60)) == .unsupported)
        #expect(MacSystemReader.fans(count: .value(2), left: .missing, right: .missing) == .unsupported)
        #expect(MacSystemReader.fans(count: .missing, left: .missing, right: .missing) == .unsupported)
    }

    @Test("SMC 數值解碼") func decode() {
        #expect(SMC.decode(type: SMC.code("sp78"), bytes: [0x37, 0x80]) == 55.5)
        #expect(SMC.decode(type: SMC.code("sp78"), bytes: [0x81, 0x00]) == -127)
        #expect(SMC.decode(type: SMC.code("ui8 "), bytes: [2]) == 2)
        #expect(SMC.decode(type: SMC.code("ui32"), bytes: [0, 0, 5, 0x59]) == 1369)
        #expect(SMC.decode(type: SMC.code("flt "), bytes: [0, 0, 0x42, 0x42]) == 48.5)
        #expect(SMC.decode(type: SMC.code("flt "), bytes: [0, 0, 0xc0, 0x7f])?.isNaN == true)
        #expect(SMC.decode(type: SMC.code("ch8*"), bytes: [0, 0, 0, 0]) == nil)
    }

    @Test("12.6 M 系列取所有感測器的平均，壞掉的不算") func averageTemperature() {
        #expect(MacSystemReader.averageTemperature([.value(40), .value(50), .value(60)]) == 50)
        #expect(MacSystemReader.averageTemperature([.value(40), .value(0), .value(-127), .value(.nan), .failed, .missing, .value(50)]) == 45)
        #expect(MacSystemReader.averageTemperature([.value(0.8), .value(-4.5), .value(38)]) == 38)   // 斷電的感測器
        #expect(MacSystemReader.averageTemperature([.failed]) == nil)
        #expect(MacSystemReader.averageTemperature([]) == nil)
    }

    #if arch(arm64)
    @Test("12.6 真的讀這台 M 系列 Mac：有 CPU 溫度") func realAppleSilicon() throws {
        let cpu = try #require(reader.temperatures()?.cpu)
        #expect((10.0..<120).contains(cpu))
    }
    #endif

    // MARK: GPU

    @Test("14.1 真的讀這台 Mac：每張顯示卡都有名稱，數值在合理範圍") func realGPUs() throws {
        let gpus = try #require(reader.gpus())
        #expect(!gpus.isEmpty)
        for g in gpus {
            #expect(!g.name.isEmpty)
            if let u = g.usage { #expect((0...100).contains(u)) }
            if let t = g.temperature { #expect((1..<130).contains(t)) }
        }
    }

    @Test("14.5 所有感測器都讀得到、但都是斷電的假數字，才是休眠") func asleep() {
        #expect(MacSystemReader.isAsleep([.value(0.8), .value(-4.5)]))
        #expect(!MacSystemReader.isAsleep([.value(0.8), .value(38)]))
        #expect(!MacSystemReader.isAsleep([.failed, .value(0.8)]))
        #expect(!MacSystemReader.isAsleep([]))
    }

    @Test("14.4 各家驅動程式的使用率欄位") func gpuUsage() {
        #expect(MacSystemReader.gpuUsage(["Device Utilization %": 12, "Renderer Utilization %": 9]) == 12)
        #expect(MacSystemReader.gpuUsage(["GPU Activity(%)": 30]) == 30)
        #expect(MacSystemReader.gpuUsage(["GPU Core Utilization": 250_000_000]) == 25)   // NVIDIA：1% 是 1000 萬
        #expect(MacSystemReader.gpuUsage(["Device Utilization %": 57, "GPU Core Utilization": 390_000_000]) == 57)
        #expect(MacSystemReader.gpuUsage(["Device Utilization %": 0, "GPU Core Utilization": 340_000_000]) == 34)   // 假的 0
        #expect(MacSystemReader.gpuUsage(["Device Utilization %": 0, "GPU Core Utilization": 0]) == 0)
        #expect(MacSystemReader.gpuUsage(["Device Utilization %": 130]) == 100)
        #expect(MacSystemReader.gpuUsage([:]) == nil)
    }

    @Test("14.6 獨顯看 VRAM，內顯和 M 系列看系統記憶體") func gpuMemory() {
        let memory = MacSystemReader.gpuMemory
        #expect(memory(["In use system memory": 500, "Alloc system memory": 900], .integrated) == 500)
        #expect(memory(["vramUsedBytes": 700, "vramFreeBytes": 300, "inUseSysMemoryBytes": 100], .discrete) == 700)
        #expect(memory(["inUseVidMemoryBytes": 0, "inUseSysMemoryBytes": 150], .integrated) == 150)   // Intel Iris Pro
        #expect(memory(["In use system memory": -1], .integrated) == nil)
        #expect(memory([:], .discrete) == nil)
    }

    @Test("14.2 依廠商分辨內顯和獨顯") func gpuKinds() {
        #expect(MacSystemReader.gpuKind(vendor: 0x8086) == .integrated)
        #expect(MacSystemReader.gpuKind(vendor: 0x106b) == .integrated)
        #expect(MacSystemReader.gpuKind(vendor: 0x10de) == .discrete)
        #expect(MacSystemReader.gpuKind(vendor: 0x1002) == .discrete)
    }

    @Test("14.1 型號可能是文字，也可能是結尾補 0 的資料") func gpuNames() {
        #expect(MacSystemReader.registryText("Apple M4") == "Apple M4")
        #expect(MacSystemReader.registryText(Data("NVIDIA GeForce GT 750M\0".utf8)) == "NVIDIA GeForce GT 750M")
        #expect(MacSystemReader.registryText(Data([0])) == nil)
        #expect(MacSystemReader.registryText(nil) == nil)
    }

    // MARK: 網路

    @Test("6.1 連線類型", arguments: [
        ("en0", "IEEE80211", NetworkLink.Kind.wifi), ("en5", "Ethernet", .ethernet),
        ("utun4", nil, .vpn), ("ipsec0", nil, .vpn), ("xyz0", nil, .other),
    ] as [(String, String?, NetworkLink.Kind)]) func kinds(name: String, type: String?, kind: NetworkLink.Kind) {
        #expect(MacSystemReader.kind(interface: name, type: type) == kind)
    }

    @Test("6.4 沒有主要連線就是未連線") func disconnected() {
        #expect(MacSystemReader.network(primary: nil, type: nil) == .disconnected)
    }
}
