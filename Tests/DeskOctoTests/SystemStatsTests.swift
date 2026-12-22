import Testing
@testable import DeskOcto

/// 名稱開頭的數字是 requirements.md 的驗收條件編號。
@Suite struct SystemStatsTests {
    // MARK: CPU

    @Test("2.2 總使用率＝系統＋使用者，加上閒置是 100%") func cpuPercentages() throws {
        let a = CPUTicks(user: 100, system: 50, idle: 800, nice: 0)
        let b = CPUTicks(user: 190, system: 88, idle: 1667, nice: 5)
        let u = try #require(CPUUsage.between(a, b))
        #expect(abs(u.user - 9.5) < 0.001)      // (90 + 5) / 1000，nice 併入使用者
        #expect(abs(u.system - 3.8) < 0.001)
        #expect(abs(u.total - 13.3) < 0.001)
        #expect(abs(u.total + u.idle - 100) < 0.001)
    }

    @Test("2.2 計數器超過上限歸零時仍算得對") func cpuCounterWraps() throws {
        let a = CPUTicks(user: UInt32.max - 9, system: 0, idle: 0, nice: 0)
        let b = CPUTicks(user: 15, system: 0, idle: 75, nice: 0)
        let u = try #require(CPUUsage.between(a, b))
        #expect(abs(u.user - 25) < 0.001)       // 走了 25，不是負數
    }

    @Test("兩次取樣之間沒有變化時，沒有結果") func cpuNoChange() {
        let a = CPUTicks(user: 1, system: 2, idle: 3, nice: 4)
        #expect(CPUUsage.between(a, a) == nil)
    }

    // MARK: 記憶體與儲存空間

    @Test("3.2 記憶體使用率＝App＋核心＋已壓縮") func memoryUsage() {
        let m = MemoryInfo(total: 16_000, app: 5_000, wired: 3_000, compressed: 4_000, pressure: 46.5)
        #expect(m.usedPercent == 75)
    }

    @Test("4.1 已用＝總量－可用") func diskUsage() {
        let d = DiskInfo(total: 1_000, available: 469)
        #expect(d.used == 531)
        #expect(abs(d.usedPercent - 53.1) < 0.001)
    }

    @Test("總量是 0 或可用大於總量時，不當掉") func degenerateTotals() {
        #expect(MemoryInfo(total: 0, app: 1, wired: 1, compressed: 1, pressure: nil).usedPercent == 0)
        #expect(DiskInfo(total: 0, available: 0).usedPercent == 0)
        #expect(DiskInfo(total: 5, available: 9).used == 0)
    }

    // MARK: 網路速度

    private func link(_ name: String = "en0", down: UInt64, up: UInt64) -> NetworkLink {
        NetworkLink(interface: name, kind: .wifi, ip: nil, received: down, sent: up)
    }

    @Test("6.2 速度＝差距 ÷ 經過秒數") func speed() {
        let s = NetworkSpeed.between(link(down: 1_000, up: 500), link(down: 5_000, up: 1_500), seconds: 2)
        #expect(s == NetworkSpeed(download: 2_000, upload: 500))
    }

    @Test("6.3 第一次取樣、換連線、計數器歸零，都還沒有速度") func speedUnavailable() {
        let now = link(down: 5_000, up: 5_000)
        #expect(NetworkSpeed.between(nil, now, seconds: 2) == nil)
        #expect(NetworkSpeed.between(link("en1", down: 0, up: 0), now, seconds: 2) == nil)
        #expect(NetworkSpeed.between(link(down: 9_000, up: 0), now, seconds: 2) == nil)
        #expect(NetworkSpeed.between(link(down: 0, up: 0), now, seconds: 0) == nil)
    }

    // MARK: 紀錄

    @Test("2.3 只留最近 2 分鐘，舊的先丟") func history() {
        var h = UsageHistory()
        #expect(h.values.isEmpty)
        for i in 1...70 { h.append(Double(i)) }
        #expect(UsageHistory.capacity == 60)    // 每 2 秒一筆 × 60 ＝ 2 分鐘
        #expect(h.values.count == 60)
        #expect(h.values.first == 11)
        #expect(h.values.last == 70)
    }

    // MARK: 文字

    @Test("2.1 百分比取到小數第一位") func percentText() {
        #expect(StatFormat.percent(13.34) == "13.3%")
        #expect(StatFormat.percent(0) == "0.0%")
        #expect(StatFormat.percent(100) == "100.0%")
    }

    @Test("4.3 儲存空間 1 GB＝10 億位元組") func diskText() {
        #expect(StatFormat.disk(DiskInfo(total: 494_384_795_648, available: 231_700_000_000)) == "262.7 / 494.4 GB")
        #expect(StatFormat.disk(DiskInfo(total: 2_000_000_000_000, available: 500_000_000_000)) == "1.50 / 2.00 TB")
    }

    @Test("3.3 記憶體 1 GB＝1024³，和活動監視器相同") func memoryText() {
        #expect(StatFormat.memory(5_905_580_032) == "5.5 GB")
    }

    @Test("6.2 速度單位自動切換", arguments: [
        (0.0, "0 byte/s"), (409.6, "410 byte/s"), (999.4, "999 byte/s"),
        (999.6, "1.0 KB/s"), (1_500, "1.5 KB/s"), (999_960, "1.0 MB/s"), (12_340_000, "12.3 MB/s"),
    ]) func speedText(value: Double, text: String) {
        #expect(StatFormat.speed(value) == text)
    }
}
