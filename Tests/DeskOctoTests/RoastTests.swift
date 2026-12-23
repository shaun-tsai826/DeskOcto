import Foundation
import Testing
@testable import DeskOcto

@Suite struct RoastTests {
    private let full = UsageState(app: "Xcode", category: .code, minutesInApp: 200, switches: 20, idleMinutes: 4,
                                  hour: 2, isWeekend: true, cpu: 91.4, minutesToEvent: 12)

    @Test("平常只有通用；各種狀態會加上對應的情境") func situations() {
        #expect(RoastSituation.matching(UsageState()) == [.general])
        var s = full
        s.idleMinutes = 0
        #expect(Set(RoastSituation.matching(s)) ==
                [.general, .lateNight, .switching, .longUse, .busyCPU, .eventSoon, .weekendWork, .code])
        #expect(RoastSituation.matching(full) == [.idle])   // 人不在，只嗆發呆
        #expect(!RoastSituation.matching(UsageState(category: .game, isWeekend: true)).contains(.weekendWork))
    }

    @Test("每個情境都有預設句子，而且記號都填得出來") func defaults() {
        #expect(Set(RoastStore.defaults.keys) == Set(RoastSituation.allCases.map(\.rawValue)))
        for (key, lines) in RoastStore.defaults {
            #expect(lines.count >= 5 && Set(lines).count == lines.count, "\(key)")
            for line in lines {
                let out = RoastStore.fill(line, full)
                #expect(out != nil && !out!.contains("{") && !out!.contains("  "), "\(line)")
            }
        }
    }

    @Test("新的一批句子接在後面；使用者自己加的保留，刪掉的不會回來") func packs() {
        let mine = ["通用": ["我自己寫的"], "深夜": ["舊句"]]
        let out = RoastStore.adding([["通用": ["新句", "我自己寫的"], "遊戲": ["新遊戲句"]]], to: mine)
        #expect(out == ["通用": ["我自己寫的", "新句"], "深夜": ["舊句"], "遊戲": ["新遊戲句"]])
        let total = RoastStore.packs.map { $0.values.map(\.count).reduce(0, +) }.reduce(0, +)
        #expect(RoastStore.defaults.values.map(\.count).reduce(0, +) == total)   // 各批之間沒有重複
    }

    @Test("記號換成當下的狀態；缺資料的句子不會被挑到") func fill() {
        #expect(RoastStore.fill("{App} 開了{多久}，CPU {CPU}", full) == "Xcode 開了 3 小時 20 分鐘，CPU 91%")
        #expect(RoastStore.fill("{幾點}了", full) == "半夜 2 點了")
        #expect(RoastStore.fill("還在 {App}", UsageState()) == nil)
        var recent: [String: [String]] = [:]
        #expect(RoastStore.pick(from: ["通用": ["還在 {App}"]], state: UsageState(), recent: &recent) == nil)
        for _ in 0..<10 {
            #expect(RoastStore.pick(from: ["通用": ["還在 {App}", "好"]], state: UsageState(), recent: &recent) == "好")
        }
    }

    @Test("詞庫刪掉某個情境時，改用其他情境；同一情境不連續重複") func pick() {
        var recent: [String: [String]] = [:], last: String?
        var s = full
        s.idleMinutes = 0
        for _ in 0..<50 {
            let q = RoastStore.pick(from: ["通用": ["甲", "乙", "丙"], "深夜": []], state: s, recent: &recent)
            #expect(q != nil && q != last)
            last = q
        }
        #expect(RoastStore.pick(from: [:], state: s, recent: &recent) == nil)
    }

    @Test("認得常見 App 的類別；遊戲看 App 自己的分類") func category() {
        #expect(AppCategory(bundleID: "com.apple.Safari", declared: nil) == .browser)
        #expect(AppCategory(bundleID: "com.microsoft.VSCode", declared: nil) == .code)
        #expect(AppCategory(bundleID: "jp.naver.line.mac", declared: nil) == .chat)
        #expect(AppCategory(bundleID: "com.x", declared: "public.app-category.puzzle-games") == .game)
        #expect(AppCategory(bundleID: "com.x", declared: nil) == nil)
    }

    @Test("計算使用時間和切換次數；離開電腦後重新計時") func tracker() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000), u = UsageTracker()
        u.activated(id: "a", name: "A", at: t0)
        #expect(u.state(idle: 0, at: t0 + 3600).minutesInApp == 60)
        #expect(u.state(idle: 0, at: t0 + 3600).switches == 0)
        u.activated(id: "b", name: "B", at: t0 + 3600)
        u.activated(id: "b", name: "B", at: t0 + 3610)                       // 同一個 App 不算切換
        u.activated(id: "com.apple.loginwindow", name: "鎖定", at: t0 + 3620)  // 鎖定畫面不算
        let s = u.state(idle: 0, at: t0 + 3720)
        #expect(s.app == "B" && s.switches == 1 && s.minutesInApp == 2)
        #expect(u.state(idle: 0, at: t0 + 3600 + 601).switches == 0)
        u.tick(idle: 60, at: t0 + 7200)
        #expect(u.state(idle: 0, at: t0 + 7200).minutesInApp == 60)
        u.tick(idle: 300, at: t0 + 7200)
        #expect(u.state(idle: 300, at: t0 + 7200).minutesInApp == 0)
        #expect(u.state(idle: 300, at: t0 + 7200).idleMinutes == 5)
    }

    @Test("在這台 Mac 上實際讀得到狀態") func live() {
        let u = UsageTracker()
        u.start()
        let s = u.state(minutesToEvent: nil)
        var recent: [String: [String]] = [:]
        #expect(s.idleMinutes >= 0 && (0..<24).contains(s.hour))
        #expect(RoastStore.pick(from: RoastStore.defaults, state: s, recent: &recent) != nil)
    }
}
