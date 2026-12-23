import Testing
@testable import DeskOcto

@Suite struct StatSectionTests {
    private func section(_ icon: PixelIcon, _ change: (inout SystemSnapshot) -> Void) throws -> StatSection {
        var s = SystemSnapshot()
        change(&s)
        return try #require(StatSection.all(from: s).first { $0.icon == icon })
    }

    @Test("1.3 由上到下是 CPU、記憶體、儲存空間、電池、風扇溫度、網路") func order() {
        #expect(StatSection.all(from: SystemSnapshot()).map(\.icon) == [.cpu, .memory, .disk, .battery, .fan, .network])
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

    @Test("12.1、12.2 左右風扇溫度與平均") func fans() throws {
        let s = try section(.fan) { $0.fans = .value(.installed(left: 55.1, right: 60.1)) }
        #expect(s.value == "平均 57.6°C")
        #expect(s.rows == [StatRow("左風扇", "55.1°C"), StatRow("右風扇", "60.1°C")])
    }

    @Test("12.3 只讀到一邊時，另一邊和平均都是無法取得") func oneFan() throws {
        let s = try section(.fan) { $0.fans = .value(.installed(left: 55, right: nil)) }
        #expect(s.value == "無法取得")
        #expect(s.rows == [StatRow("左風扇", "55.0°C"), StatRow("右風扇", "無法取得")])
    }

    @Test("12.4 不支援的機型") func noFans() throws {
        let s = try section(.fan) { $0.fans = .value(.unsupported) }
        #expect(s.value == "此機型不支援")
        #expect(s.rows.isEmpty)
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
        s.cpu = .failed; s.memory = .failed; s.disk = .failed; s.battery = .failed; s.fans = .failed; s.network = .failed
        #expect(StatSection.all(from: s).allSatisfy { $0.value == "無法取得" })
    }

    @Test("3.2、4.2 長條 20 格，每格 5%", arguments: [(0.0, 0), (2.0, 0), (53.1, 11), (78.5, 16), (100.0, 20)])
    func barCells(percent: Double, lit: Int) { #expect(PixelBar.litCells(percent) == lit) }

    @Test("像素圖示都是 12×12") func iconGrids() {
        for i in PixelIcon.allCases { #expect(i.rows.count == 12 && i.rows.allSatisfy { $0.count == 12 }) }
    }
}
