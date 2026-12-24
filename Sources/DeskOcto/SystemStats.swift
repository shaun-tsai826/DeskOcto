import Foundation

/// 系統資訊的資料結構與純計算。這裡不碰 macOS 的讀取方式，所以可以直接測試。

/// CPU 從開機累計到現在的計數；要兩次相減才知道這段時間有多忙。
struct CPUTicks: Equatable {
    var user: UInt32, system: UInt32, idle: UInt32, nice: UInt32
}

struct CPUUsage: Equatable {
    var user: Double, system: Double
    var total: Double { user + system }
    var idle: Double { 100 - total }

    /// 兩次取樣之間的使用率。用 &- 相減，計數器超過上限歸零時也不會出錯。
    static func between(_ a: CPUTicks, _ b: CPUTicks) -> CPUUsage? {
        let user = Double(b.user &- a.user) + Double(b.nice &- a.nice)
        let system = Double(b.system &- a.system)
        let all = user + system + Double(b.idle &- a.idle)
        guard all > 0 else { return nil }
        return CPUUsage(user: user / all * 100, system: system / all * 100)
    }
}

/// 單位都是位元組。
struct MemoryInfo: Equatable {
    var total: UInt64, app: UInt64, wired: UInt64, compressed: UInt64
    var pressure: Double?   // 百分比；讀不到時是 nil
    var usedPercent: Double { percent(Double(app) + Double(wired) + Double(compressed), of: total) }
}

struct DiskInfo: Equatable {
    var total: UInt64, available: UInt64
    var used: UInt64 { total > available ? total - available : 0 }
    var usedPercent: Double { percent(Double(used), of: total) }
}

private func percent(_ part: Double, of total: UInt64) -> Double {
    total > 0 ? min(100, part / Double(total) * 100) : 0
}

enum BatteryInfo: Equatable {
    enum State { case charging, onBattery, pluggedIn }
    case notInstalled
    case installed(percent: Int, state: State)
}

/// 一張顯示卡。
struct GPUInfo: Equatable {
    enum Kind { case integrated, discrete }   // 內顯（含 M 系列）、獨顯
    var kind: Kind
    var name: String
    var cores: Int?            // 只有 M 系列有
    var usage: Double?         // 百分比；讀不到時是 nil
    var memory: UInt64?        // 使用中的記憶體（位元組）；讀不到時是 nil
    var temperature: Double?   // 攝氏；讀不到時是 nil
    var isAsleep = false       // 閒置斷電中，這時沒有溫度
}

/// 溫度區的內容。
struct TemperatureInfo: Equatable {
    var cpu: Double?     // 攝氏；沒有感測器或讀取失敗時是 nil
    var fans: FanInfo?   // nil 代表讀取失敗
}

/// 風扇旁散熱片的溫度（攝氏）。風扇本身沒有溫度計，這是離左右風扇最近的感測器。
enum FanInfo: Equatable {
    case unsupported                            // 沒有左右兩顆風扇，或沒有對應的感測器
    case installed(left: Double?, right: Double?)   // 某一邊讀不到時是 nil

    /// 兩邊都讀得到才算平均，免得把單邊的溫度當成平均。
    static func average(_ left: Double?, _ right: Double?) -> Double? {
        guard let left, let right else { return nil }
        return (left + right) / 2
    }
}

struct NetworkLink: Equatable {
    enum Kind { case wifi, ethernet, vpn, other }
    var interface: String
    var kind: Kind
    var ip: String?
    var received: UInt64, sent: UInt64   // 累計位元組數
}

enum NetworkInfo: Equatable {
    case disconnected
    case connected(NetworkLink)
}

/// 每秒幾個位元組。
struct NetworkSpeed: Equatable {
    var download: Double, upload: Double

    /// 第一次取樣、換了連線或計數器歸零時，沒有可以比較的對象，回傳 nil。
    static func between(_ a: NetworkLink?, _ b: NetworkLink, seconds: Double) -> NetworkSpeed? {
        guard let a, a.interface == b.interface, seconds > 0,
              b.received >= a.received, b.sent >= a.sent else { return nil }
        return NetworkSpeed(download: Double(b.received - a.received) / seconds,
                            upload: Double(b.sent - a.sent) / seconds)
    }
}

/// 最近 2 分鐘的 CPU 使用率（每 2 秒一筆），只放在記憶體裡。
struct UsageHistory: Equatable {
    static let capacity = 60
    private(set) var values: [Double] = []

    mutating func append(_ v: Double) {
        values.append(v)
        if values.count > Self.capacity { values.removeFirst(values.count - Self.capacity) }
    }
}

/// 把數字變成面板上的文字。
enum StatFormat {
    static func percent(_ v: Double) -> String { String(format: "%.1f%%", v) }

    static func temperature(_ v: Double) -> String { String(format: "%.1f°C", v) }

    /// 和「活動監視器」一樣，1 GB＝1024³。
    static func memory(_ bytes: UInt64) -> String { String(format: "%.1f GB", Double(bytes) / 1_073_741_824) }

    /// 和 Finder 一樣，1 GB＝10 億位元組。
    static func disk(_ d: DiskInfo) -> String {
        if d.total >= 1_000_000_000_000 {
            return String(format: "%.2f / %.2f TB", Double(d.used) / 1e12, Double(d.total) / 1e12)
        }
        return String(format: "%.1f / %.1f GB", Double(d.used) / 1e9, Double(d.total) / 1e9)
    }

    /// 門檻用四捨五入後的值判斷，才不會出現「1000 byte/s」。
    static func speed(_ v: Double) -> String {
        if v < 999.5 { return String(format: "%.0f byte/s", v) }
        if v < 999_950 { return String(format: "%.1f KB/s", v / 1e3) }
        return String(format: "%.1f MB/s", v / 1e6)
    }
}
