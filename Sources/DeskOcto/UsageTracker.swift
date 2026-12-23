import AppKit

/// 目前用的 App 屬於哪一類，用來挑對應的嘲諷。
enum AppCategory {
    case browser, code, chat, media, office, game

    private static let known: [(AppCategory, [String])] = [
        (.browser, ["com.apple.safari", "com.google.chrome", "org.mozilla.", "com.microsoft.edgemac", "com.brave.",
                    "company.thebrowser.", "com.operasoftware.", "com.vivaldi."]),
        (.code, ["com.apple.dt.xcode", "com.apple.terminal", "com.microsoft.vscode", "com.googlecode.iterm2",
                 "com.jetbrains.", "org.eclipse.", "com.sublimetext.", "dev.zed.", "com.mitchellh.ghostty",
                 "dev.warp.", "com.todesktop.230313mzl4w4u92", "com.anthropic.claude"]),
        (.chat, ["jp.naver.line", "com.tinyspeck.slackmacgap", "com.hnc.discord", "com.apple.mobilesms",
                 "com.microsoft.teams", "ru.keepcoder.telegram", "org.telegram.", "net.whatsapp.", "com.facebook.archon"]),
        (.media, ["com.apple.tv", "com.apple.music", "com.apple.podcasts", "com.spotify.", "org.videolan.vlc",
                  "com.colliderli.iina", "com.apple.quicktimeplayerx"]),
        (.office, ["com.microsoft.word", "com.microsoft.excel", "com.microsoft.powerpoint", "com.apple.iwork.",
                   "com.microsoft.outlook", "com.apple.mail", "notion.id", "md.obsidian"]),
    ]

    /// `declared` 是 App 自己在 Info.plist 填的分類，只用來認出遊戲。
    init?(bundleID: String, declared: String?) {
        let id = bundleID.lowercased()
        if let hit = Self.known.first(where: { $0.1.contains { id.hasPrefix($0) } }) { self = hit.0 }
        else if declared?.lowercased().contains("games") == true { self = .game }
        else { return nil }
    }

    var isWork: Bool { self == .code || self == .office }
}

/// 嘲諷時要用的使用狀態。只有當下的數字，不存檔、不外傳。
struct UsageState {
    var app: String?
    var category: AppCategory?
    var minutesInApp = 0
    var switches = 0          // 最近 10 分鐘切換 App 的次數
    var idleMinutes = 0       // 多久沒動鍵盤滑鼠
    var hour = 12
    var isWeekend = false
    var cpu: Double?
    var minutesToEvent: Int?
}

/// 記住目前用哪個 App、用了多久、切換得多頻繁。只看 App 名稱，不讀視窗標題或內容。
final class UsageTracker {
    private static let switchWindow: TimeInterval = 10 * 60
    /// 離開這麼久，就不算「一直在用」，回來後重新計時。
    private static let awayAfter: TimeInterval = 5 * 60
    /// 鎖定畫面和螢幕保護程式不算在用 App。
    private static let ignored: Set<String> = ["com.apple.loginwindow", "com.apple.ScreenSaver.Engine"]

    var cpu: Double?
    private(set) var app: (id: String, name: String, declared: String?)?
    private var since = Date()
    private var switchTimes: [Date] = []

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] n in
            if let a = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication { self?.activated(a) }
        }
        // 睡眠的時間不能算成「一直在用」
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.since = Date()
        }
        if let a = NSWorkspace.shared.frontmostApplication { activated(a) }
    }

    private func activated(_ a: NSRunningApplication) {
        guard a != .current, let id = a.bundleIdentifier, let name = a.localizedName else { return }
        let declared = a.bundleURL.flatMap(Bundle.init(url:))?.infoDictionary?["LSApplicationCategoryType"] as? String
        activated(id: id, name: name, declared: declared, at: Date())
    }

    func activated(id: String, name: String, declared: String? = nil, at now: Date) {
        guard !Self.ignored.contains(id), id != app?.id else { return }
        if app != nil { switchTimes.append(now) }
        switchTimes.removeAll { now.timeIntervalSince($0) > Self.switchWindow }
        app = (id, name, declared)
        since = now
    }

    /// 定期呼叫，離開電腦時把使用時間歸零。
    func tick() { tick(idle: Self.idleSeconds, at: Date()) }
    func tick(idle: TimeInterval, at now: Date) { if idle >= Self.awayAfter { since = now } }

    func state(minutesToEvent: Int?) -> UsageState {
        state(idle: Self.idleSeconds, at: Date(), minutesToEvent: minutesToEvent)
    }

    func state(idle: TimeInterval, at now: Date, minutesToEvent: Int? = nil, calendar: Calendar = .current) -> UsageState {
        UsageState(app: app?.name, category: app.flatMap { AppCategory(bundleID: $0.id, declared: $0.declared) },
                   minutesInApp: max(0, Int(now.timeIntervalSince(since) / 60)),
                   switches: switchTimes.filter { now.timeIntervalSince($0) <= Self.switchWindow }.count,
                   idleMinutes: Int(idle / 60), hour: calendar.component(.hour, from: now),
                   isWeekend: calendar.isDateInWeekend(now), cpu: cpu, minutesToEvent: minutesToEvent)
    }

    /// 距離上次動鍵盤或滑鼠幾秒；不需要任何權限，也不知道按了什麼。
    private static var idleSeconds: TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }
}
