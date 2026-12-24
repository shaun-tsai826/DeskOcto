import Foundation
import Testing
@testable import DeskOcto

/// 假的讀取器：記下被讀了幾次，並照設定回傳資料。
private final class FakeReader: SystemReading {
    var calls: [String] = []
    var ticks: CPUTicks? = CPUTicks(user: 0, system: 0, idle: 0, nice: 0)
    var mem: MemoryInfo? = MemoryInfo(total: 100, app: 10, wired: 10, compressed: 10, pressure: 40)
    var net: NetworkInfo? = .connected(NetworkLink(interface: "en0", kind: .wifi, ip: "10.0.0.2", received: 0, sent: 0))

    func cpuTicks() -> CPUTicks? { calls.append("cpu"); return ticks }
    func memory() -> MemoryInfo? { calls.append("memory"); return mem }
    func disk() -> DiskInfo? { calls.append("disk"); return DiskInfo(total: 100, available: 40) }
    func battery() -> BatteryInfo? { calls.append("battery"); return .notInstalled }
    func temperatures() -> TemperatureInfo? {
        calls.append("temperatures")
        return TemperatureInfo(cpu: 80, fans: .installed(left: 55, right: 60))
    }
    func gpus() -> [GPUInfo]? { calls.append("gpus"); return [GPUInfo(kind: .integrated, name: "Apple M4", usage: 12, temperature: 40)] }
    func network() -> NetworkInfo? { calls.append("network"); return net }

    func work(busy: UInt32, idle: UInt32) { ticks!.user += busy; ticks!.idle += idle }
    func transfer(down: UInt64, up: UInt64) {
        guard case .connected(var l) = net else { return }
        l.received += down; l.sent += up; net = .connected(l)
    }
}

@Suite struct SystemMonitorTests {
    private let reader = FakeReader()
    private let clock = Clock()
    private final class Clock { var now = 100.0 }
    private func make() -> SystemMonitor { SystemMonitor(reader: reader, now: { [clock] in clock.now }) }

    @Test("10.2 面板關著時只讀 CPU") func closedReadsOnlyCPU() {
        let m = make()
        m.sample(); m.sample()
        #expect(Set(reader.calls) == ["cpu"])
    }

    @Test("10.2 打開面板馬上讀其他各區，關掉後又只讀 CPU") func openReadsEverything() {
        let m = make()
        m.sample()
        m.isDetailed = true
        #expect(Set(reader.calls) == ["cpu", "gpus", "memory", "disk", "battery", "temperatures", "network"])
        #expect(m.snapshot.memory == .value(reader.mem!))
        m.isDetailed = false
        reader.calls = []
        m.sample()
        #expect(reader.calls == ["cpu"])
    }

    @Test("2.3 第一次取樣只當基準，第二次才有使用率和紀錄") func cpuNeedsTwoSamples() {
        let m = make()
        m.sample()
        #expect(m.snapshot.cpu == .pending)
        #expect(m.snapshot.history.values.isEmpty)
        reader.work(busy: 25, idle: 75)
        m.sample()
        #expect(m.snapshot.cpu == .value(CPUUsage(user: 25, system: 0)))
        #expect(m.snapshot.history.values == [25])
    }

    @Test("6.3 剛打開面板沒有速度，下一次更新才有") func speedAfterSecondSample() {
        let m = make()
        m.isDetailed = true
        #expect(m.snapshot.speed == nil)
        reader.transfer(down: 4_000, up: 1_000)
        clock.now += 2
        m.sample()
        #expect(m.snapshot.speed == NetworkSpeed(download: 2_000, upload: 500))
    }

    @Test("6.3 關掉再打開，不會拿很久以前的數字算速度") func speedResetsOnReopen() {
        let m = make()
        m.isDetailed = true
        m.isDetailed = false
        reader.transfer(down: 9_000, up: 9_000)
        clock.now += 600
        m.isDetailed = true
        #expect(m.snapshot.speed == nil)
    }

    @Test("1.6 某一項讀取失敗，其他項目照常") func failureIsIsolated() {
        reader.mem = nil
        reader.ticks = nil
        let m = make()
        m.isDetailed = true
        m.sample()
        #expect(m.snapshot.cpu == .failed)
        #expect(m.snapshot.memory == .failed)
        #expect(m.snapshot.disk == .value(DiskInfo(total: 100, available: 40)))
    }

    @Test("1.4 每次取樣都通知畫面，間隔 2 秒") func notifies() {
        let m = make()
        var n = 0
        m.onUpdate = { _ in n += 1 }
        m.sample(); m.sample()
        #expect(n == 2)
        #expect(SystemMonitor.interval == 2)
    }

    @Test("14.1 打開面板後隔滿 2 秒才再讀，顯示卡使用率才不會變成假的 0%") func rescheduleOnOpen() throws {
        let m = SystemMonitor(reader: FakeReader())
        m.start()
        Thread.sleep(forTimeInterval: 0.3)
        #expect(try #require(m.nextSample).timeIntervalSinceNow < 1.8)
        m.isDetailed = true
        #expect(try #require(m.nextSample).timeIntervalSinceNow > 1.9)
    }
}
