import EventKit
import Foundation

/// 透過 Mac 內建「行事曆」讀取行程（在系統設定加入 Google 帳號後，Google 行事曆也會出現在這裡）。
final class CalendarService {
    private let store = EKEventStore()
    var onChange: (() -> Void)?

    init() {
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            self?.onChange?()
        }
    }

    var isAuthorized: Bool {
        let s = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14.0, *) { return s == .fullAccess }
        return s == .authorized
    }

    /// 使用者已經明確拒絕過，只能到系統設定開。
    var isDenied: Bool {
        let s = EKEventStore.authorizationStatus(for: .event)
        return s == .denied || s == .restricted
    }

    func requestAccess(_ done: @escaping (Bool) -> Void) {
        if isAuthorized { done(true); return }
        let finish: (Bool, Error?) -> Void = { ok, _ in DispatchQueue.main.async { done(ok) } }
        if #available(macOS 14.0, *) {
            store.requestFullAccessToEvents(completion: finish)
        } else {
            store.requestAccess(to: .event, completion: finish)
        }
    }

    /// 時間範圍內的行程，依開始時間排序。
    func events(from start: Date, to end: Date) -> [EKEvent] {
        guard isAuthorized else { return [] }
        let pred = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: pred).sorted { $0.startDate < $1.startDate }
    }

    func todayEvents() -> [EKEvent] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        return events(from: start, to: cal.date(byAdding: .day, value: 1, to: start)!)
    }

    /// 今天接下來第一個有時間的行程（不含全天行程）。
    func nextTimedEventToday() -> EKEvent? {
        let now = Date()
        return todayEvents().first { !$0.isAllDay && $0.startDate > now }
    }
}
