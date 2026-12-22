import AppKit
import EventKit

/// 決定寵物什麼時候說話、說什麼：隨機台詞、穿插下一個行程、行程前 10 分鐘提醒、每天第一次報今天行程。
final class Chatter {
    /// 開發用：`--chatty` 讓牠每 8～15 秒就說一次話。
    private static let chatty = CommandLine.arguments.contains("--chatty")
    private static let remindBefore: TimeInterval = 10 * 60
    private static let calendarLineChance = 0.33

    private let controller: PetController
    let quotes = QuoteStore()
    let calendar = CalendarService()
    private var timer: Timer?
    private var nextChatAt = Date()
    private var reminded = Set<String>()
    private let timeFormat: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    init(controller: PetController) {
        self.controller = controller
    }

    func start() {
        if !quotes.load() { Alerts.show(Strings.errQuotesBroken, info: Strings.errQuotesBrokenInfo) }
        scheduleNextChat()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.tick() }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil,
                                                          queue: .main) { [weak self] _ in
            self?.morningSummaryIfNeeded()
        }
        if Settings.remindersEnabled {
            calendar.requestAccess { [weak self] _ in
                // 等牠從天上掉下來再報
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self?.morningSummaryIfNeeded() }
            }
        }
    }

    // MARK: - 選單用

    func sayNow() {
        if let q = quotes.random() { controller.say(q, urgent: true) }
    }

    func sayToday() {
        guard ensureCalendar() else { return }
        controller.say(todaySummary(), urgent: true)
    }

    func setRemindersEnabled(_ on: Bool) {
        Settings.remindersEnabled = on
        if on { _ = ensureCalendar() }
    }

    func reloadQuotes() {
        if !quotes.load() { Alerts.show(Strings.errQuotesBroken, info: Strings.errQuotesBrokenInfo) }
    }

    /// 還沒授權就請求；被拒絕過就打開系統設定的行事曆權限頁。
    @discardableResult
    func ensureCalendar() -> Bool {
        if calendar.isAuthorized { return true }
        if calendar.isDenied {
            Alerts.show(Strings.calendarDenied, info: Strings.calendarDeniedInfo)
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                NSWorkspace.shared.open(url)
            }
        } else {
            calendar.requestAccess { _ in }
        }
        return false
    }

    // MARK: - 每 5 秒檢查一次

    private func tick() {
        if Settings.remindersEnabled { checkReminders() }
        guard Settings.chatterEnabled, Date() >= nextChatAt else { return }
        if controller.say(chatLine(), urgent: false) { scheduleNextChat() }
        else { nextChatAt = Date().addingTimeInterval(20) }   // 牠在忙（躲著、睡覺、被拖著），等一下再說
    }

    private func scheduleNextChat() {
        nextChatAt = Date().addingTimeInterval(Self.chatty ? .random(in: 8...15) : .random(in: 300...600))
    }

    /// 平常說話：大約三次有一次改說下一個行程。
    private func chatLine() -> String {
        if Settings.remindersEnabled, Double.random(in: 0..<1) < Self.calendarLineChance,
           let e = calendar.nextTimedEventToday() {
            return Strings.nextEvent(time: timeFormat.string(from: e.startDate), title: title(e))
        }
        return quotes.random() ?? Strings.noQuotes
    }

    private func checkReminders() {
        let now = Date()
        for e in calendar.events(from: now, to: now.addingTimeInterval(Self.remindBefore)) where !e.isAllDay {
            let key = "\(e.eventIdentifier ?? e.title ?? "")@\(e.startDate.timeIntervalSince1970)"
            guard e.startDate > now, !reminded.contains(key) else { continue }
            reminded.insert(key)
            let minutes = max(1, Int((e.startDate.timeIntervalSince(now) / 60).rounded(.up)))
            controller.say(Strings.reminder(minutes: minutes, title: title(e)), urgent: true)
            return   // 一次只講一個，下一輪再講下一個
        }
    }

    private func morningSummaryIfNeeded() {
        guard Settings.remindersEnabled, calendar.isAuthorized else { return }
        let today = ISO8601DateFormatter.string(from: Date(), timeZone: .current, formatOptions: [.withFullDate])
        guard Settings.lastSummaryDay != today else { return }
        Settings.lastSummaryDay = today
        controller.say(todaySummary(), urgent: true)
    }

    private func todaySummary() -> String {
        let events = calendar.todayEvents()
        guard !events.isEmpty else { return Strings.noEventsToday }
        if let next = calendar.nextTimedEventToday() {
            return Strings.todaySummary(count: events.count, time: timeFormat.string(from: next.startDate), title: title(next))
        }
        return Strings.todaySummaryNoneLeft(count: events.count)
    }

    private func title(_ e: EKEvent) -> String {
        let t = e.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return t.isEmpty ? Strings.untitledEvent : t
    }
}
