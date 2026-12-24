import Testing
@testable import DeskOcto

@Suite struct StatSectionTests {
    private func section(_ icon: PixelIcon, _ change: (inout SystemSnapshot) -> Void) throws -> StatSection {
        var s = SystemSnapshot()
        change(&s)
        return try #require(StatSection.all(from: s).first { $0.icon == icon })
    }

    @Test("1.3 由上到下是 CPU、GPU、記憶體、儲存空間、電池、溫度、網路") func order() {
        #expect(StatSection.all(from: SystemSnapshot()).map(\.icon) == [.cpu, .gpu, .memory, .disk, .battery, .temperature, .network])
    }

    @Test("2.1 CPU 顯示總使用率、系統、使用者、閒置") func cpu() throws {
        let s = try section(.cpu) {
            $0.cpu = .value(CPUUsage(user: 9.5, system: 3.8))
            $0.history.append(13.3)
        }
        #expect(s.value == "13.3%")
        #expect(s.rows == [StatRow("系統", "3.8%"), StatRow("使用者", "9.5%"), StatRow("閒置", "86.7%")])
        #expect(s.graphic == .history([13.3]))
    }

    @Test("1.4 CPU 還沒有數字時，行數相同，面板高度不跳動") func cpuPending() throws {
        let s = try section(.cpu) { _ in }
        #expect(s.value == "—")
        #expect(s.rows.count == 3)
    }

    @Test("3.1 記憶體的五個數字") func memory() throws {
        let gb: UInt64 = 1_073_741_824
        let s = try section(.memory) {
            $0.memory = .value(MemoryInfo(total: 16 * gb, app: 5 * gb, wired: 3 * gb, compressed: 4 * gb, pressure: 46.5))
        }
        #expect(s.value == "75.0%")
        #expect(s.rows == [StatRow("壓力", "46.5%"), StatRow("App 記憶體", "5.0 GB"),
                           StatRow("系統核心記憶體", "3.0 GB"), StatRow("已壓縮", "4.0 GB")])
        #expect(s.graphic == .bar(75))
    }

    @Test("4.1 儲存空間") func disk() throws {
        let s = try section(.disk) { $0.disk = .value(DiskInfo(total: 494_400_000_000, available: 231_700_000_000)) }
        #expect(s.value == "53.1%")
        #expect(s.rows == [StatRow("已用 / 總容量", "262.7 / 494.4 GB")])
    }

    @Test("5.1、5.2 電池") func battery() throws {
        #expect(try section(.battery) { $0.battery = .value(.notInstalled) }.value == "未安裝")
        let s = try section(.battery) { $0.battery = .value(.installed(percent: 82, state: .charging)) }
        #expect(s.value == "82%")
        #expect(s.rows == [StatRow("狀態", "充電中")])
    }

    private func temperature(cpu: Double?, _ fans: FanInfo?) throws -> StatSection {
        try section(.temperature) { $0.temperatures = .value(TemperatureInfo(cpu: cpu, fans: fans)) }
    }

    @Test("12.1、12.2、12.5 CPU、左右風扇溫度與風扇平均") func temperatures() throws {
        let s = try temperature(cpu: 80.4, .installed(left: 55.1, right: 60.1))
        #expect(s.title == "溫度" && s.value == "風扇平均 57.6°C")
        #expect(s.rows == [StatRow("CPU", "80.4°C"), StatRow("左風扇", "55.1°C"), StatRow("右風扇", "60.1°C")])
    }

    @Test("12.3 讀不到的那一項顯示無法取得，其他照常") func partial() throws {
        var s = try temperature(cpu: 80, .installed(left: 55, right: nil))
        #expect(s.value == "無法取得")
        #expect(s.rows == [StatRow("CPU", "80.0°C"), StatRow("左風扇", "55.0°C"), StatRow("右風扇", "無法取得")])
        s = try temperature(cpu: nil, .installed(left: 55, right: 60))
        #expect(s.value == "風扇平均 57.5°C" && s.rows[0] == StatRow("CPU", "無法取得"))
        s = try temperature(cpu: 80, nil)
        #expect(s.value == "無法取得" && s.rows == [StatRow("CPU", "80.0°C")])
    }

    @Test("12.4 風扇不支援時只顯示 CPU；都沒有才是不支援") func unsupported() throws {
        var s = try temperature(cpu: 61.2, .unsupported)
        #expect(s.value == "CPU 61.2°C" && s.rows.isEmpty)
        s = try temperature(cpu: nil, .unsupported)
        #expect(s.value == "此機型不支援" && s.rows.isEmpty)
    }

    private func gpus(_ list: [GPUInfo]) -> [StatSection] {
        var s = SystemSnapshot()
        s.gpus = .value(list)
        return StatSection.all(from: s).filter { $0.icon == .gpu }
    }

    private let iris = GPUInfo(kind: .integrated, name: "Intel Iris Pro", usage: 5, memory: 536_870_912, temperature: 55)
    private let nvidia = GPUInfo(kind: .discrete, name: "NVIDIA GeForce GT 750M", usage: 30, memory: 1_073_741_824, temperature: 60)
    private let m4 = GPUInfo(kind: .integrated, name: "Apple M4", cores: 10, usage: 12, memory: 536_870_912, temperature: 41.26)

    @Test("14.1、14.6 只有一張顯示卡時標題是 GPU，有核心數時接在型號後面") func singleGPU() {
        #expect(gpus([m4]) == [StatSection(icon: .gpu, title: "GPU", value: "12.0%",
                                           rows: [StatRow("型號", "Apple M4（10 核心）"), StatRow("使用中的記憶體", "0.5 GB")],
                                           graphic: .bar(12))])
    }

    @Test("14.2 內顯、獨顯各一區，內顯在上") func dualGPU() {
        let s = gpus([nvidia, iris])
        #expect(s.map(\.title) == ["內顯", "獨顯"])
        #expect(s.map(\.value) == ["5.0%", "30.0%"])
        #expect(s[1].rows == [StatRow("型號", "NVIDIA GeForce GT 750M"), StatRow("使用中的記憶體", "1.0 GB")])
    }

    @Test("14.3 某張卡的某項讀不到，只有那一項顯示無法取得") func partialGPU() {
        var a = iris, b = nvidia
        a.memory = nil; b.usage = nil
        let s = gpus([a, b])
        #expect(s[0].value == "5.0%" && s[0].rows[1].value == "無法取得")
        #expect(s[1].value == "無法取得" && s[1].rows[1].value == "1.0 GB" && s[1].graphic == .none)
    }

    private func temperature(cpu: Double?, _ fans: FanInfo?, gpus: [GPUInfo]) throws -> StatSection {
        try section(.temperature) {
            $0.temperatures = .value(TemperatureInfo(cpu: cpu, fans: fans)); $0.gpus = .value(gpus)
        }
    }

    @Test("12.7 GPU 溫度在溫度區：有風扇時排在 CPU 後面") func gpuTemperatureWithFans() throws {
        let s = try temperature(cpu: 80, .installed(left: 55, right: 60), gpus: [nvidia, iris])
        #expect(s.value == "風扇平均 57.5°C")
        #expect(s.rows == [StatRow("CPU", "80.0°C"), StatRow("內顯", "55.0°C"), StatRow("獨顯", "60.0°C"),
                           StatRow("左風扇", "55.0°C"), StatRow("右風扇", "60.0°C")])
    }

    @Test("12.7 沒有風扇時，標題列是 CPU，下面是 GPU；休眠和讀不到分開顯示") func gpuTemperatureWithoutFans() throws {
        #expect(try temperature(cpu: 61, .unsupported, gpus: [m4]).value == "CPU 61.0°C")
        #expect(try temperature(cpu: 61, .unsupported, gpus: [m4]).rows == [StatRow("GPU", "41.3°C")])
        var g = m4
        g.temperature = nil
        #expect(try temperature(cpu: 61, .unsupported, gpus: [g]).rows == [StatRow("GPU", "無法取得")])
        #expect(try temperature(cpu: nil, .unsupported, gpus: [g]).value == "此機型不支援")
        g.isAsleep = true
        #expect(try temperature(cpu: 61, .unsupported, gpus: [g]).rows == [StatRow("GPU", "休眠中")])
        let s = try temperature(cpu: nil, .unsupported, gpus: [m4])
        #expect(s.value == "GPU 41.3°C" && s.rows.isEmpty)
    }

    private let wifi = NetworkInfo.connected(NetworkLink(interface: "en0", kind: .wifi, ip: "10.0.0.2", received: 0, sent: 0))

    @Test("6.1～6.3 網路類型、IP、速度") func network() throws {
        var s = try section(.network) { $0.network = .value(wifi) }
        #expect(s.value == "Wi-Fi")
        #expect(s.rows == [StatRow("本地 IP", "10.0.0.2"), StatRow("上傳", "—"), StatRow("下載", "—")])
        s = try section(.network) { $0.network = .value(wifi); $0.speed = NetworkSpeed(download: 614, upload: 1_500) }
        #expect(s.rows.suffix(2) == [StatRow("上傳", "1.5 KB/s"), StatRow("下載", "614 byte/s")])
    }

    @Test("6.4 沒有網路") func disconnected() throws {
        let s = try section(.network) { $0.network = .value(.disconnected) }
        #expect(s.value == "未連線")
        #expect(s.rows.isEmpty)
    }

    @Test("1.6 讀取失敗顯示「無法取得」") func failures() {
        var s = SystemSnapshot()
        s.cpu = .failed; s.gpus = .failed; s.memory = .failed; s.disk = .failed; s.battery = .failed; s.temperatures = .failed; s.network = .failed
        #expect(StatSection.all(from: s).allSatisfy { $0.value == "無法取得" })
    }

    @Test("3.2、4.2 長條 20 格，每格 5%", arguments: [(0.0, 0), (2.0, 0), (53.1, 11), (78.5, 16), (100.0, 20)])
    func barCells(percent: Double, lit: Int) { #expect(PixelBar.litCells(percent) == lit) }

    @Test("像素圖示都是 12×12") func iconGrids() {
        for i in PixelIcon.allCases { #expect(i.rows.count == 12 && i.rows.allSatisfy { $0.count == 12 }) }
    }
}
