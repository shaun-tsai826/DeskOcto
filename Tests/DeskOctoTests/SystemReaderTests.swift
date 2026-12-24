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
        #expect(MacSystemReader.cpuTemperature([.value(82), .value(67)]) == 82)
        #expect(MacSystemReader.cpuTemperature([.missing, .value(67)]) == 67)
        #expect(MacSystemReader.cpuTemperature([.value(-127), .failed]) == nil)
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
        #expect(SMC.decode(type: SMC.code("flt "), bytes: [0, 0, 0, 0]) == nil)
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
