import CoreGraphics
import Foundation

/// 使用者偏好（存在 UserDefaults）。
enum Settings {
    private static let d = UserDefaults.standard

    /// 可選的大小：每個像素在螢幕上幾點。
    static let scales: [(name: String, value: CGFloat)] = [
        (Strings.sizeSmall, 2), (Strings.sizeMedium, 3), (Strings.sizeLarge, 4),
    ]

    static var speciesID: String {
        get { d.string(forKey: "species") ?? Pets.all[0].id }
        set { d.set(newValue, forKey: "species") }
    }

    static var chatterEnabled: Bool {
        get { d.object(forKey: "chatter") as? Bool ?? true }
        set { d.set(newValue, forKey: "chatter") }
    }

    /// 隨機說話的頻率。
    static var chatFrequency: ChatFrequency {
        get { d.string(forKey: "chatFrequency").flatMap(ChatFrequency.init) ?? .normal }
        set { d.set(newValue.rawValue, forKey: "chatFrequency") }
    }

    /// 最近說過的台詞，由舊到新，用來避免重複。
    static var recentQuotes: [String] {
        get { d.stringArray(forKey: "recentQuotes") ?? [] }
        set { d.set(newValue, forKey: "recentQuotes") }
    }

    /// 嘲諷模式：說話時改成依使用狀態嗆人，預設關閉。
    static var roastEnabled: Bool {
        get { d.bool(forKey: "roast") }
        set { d.set(newValue, forKey: "roast") }
    }

    /// roasts.json 已經收到幾批內建句子；0.7.0 還沒有這個紀錄，當時只有第一批。
    static var roastPacksDelivered: Int {
        get { d.object(forKey: "roastPacks") as? Int ?? 1 }
        set { d.set(newValue, forKey: "roastPacks") }
    }

    /// 每個情境最近說過的嘲諷（填入狀態之前的原句），用來避免重複。
    static var recentRoasts: [String: [String]] {
        get { d.dictionary(forKey: "recentRoasts") as? [String: [String]] ?? [:] }
        set { d.set(newValue, forKey: "recentRoasts") }
    }

    static var remindersEnabled: Bool {
        get { d.object(forKey: "reminders") as? Bool ?? true }
        set { d.set(newValue, forKey: "reminders") }
    }

    /// 選單列圖示是否隨 CPU 使用率伸縮。
    static var loadAnimationEnabled: Bool {
        get { d.object(forKey: "loadAnimation") as? Bool ?? true }
        set { d.set(newValue, forKey: "loadAnimation") }
    }

    /// 選單列圖示的樣式。
    static var iconStyle: IconStyle {
        get { d.string(forKey: "iconStyle").flatMap(IconStyle.init) ?? .color }
        set { d.set(newValue.rawValue, forKey: "iconStyle") }
    }

    /// 上一次報「今天行程」的日期（yyyy-MM-dd），一天只報一次。
    static var lastSummaryDay: String? {
        get { d.string(forKey: "lastSummaryDay") }
        set { d.set(newValue, forKey: "lastSummaryDay") }
    }

    static var scale: CGFloat {
        get { let v = d.double(forKey: "scale"); return v > 0 ? CGFloat(v) : 3 }
        set { d.set(Double(newValue), forKey: "scale") }
    }
}
