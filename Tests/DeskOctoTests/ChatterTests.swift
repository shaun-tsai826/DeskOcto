import Foundation
import Testing
@testable import DeskOcto

@Suite(.serialized) struct ChatterTests {
    @Test("說話頻率預設是普通，選過會記住") func frequencySetting() {
        let key = "chatFrequency"
        let old = UserDefaults.standard.object(forKey: key)
        defer { UserDefaults.standard.set(old, forKey: key) }
        UserDefaults.standard.removeObject(forKey: key)
        #expect(Settings.chatFrequency == .normal)
        Settings.chatFrequency = .often
        #expect(Settings.chatFrequency == .often)
        UserDefaults.standard.set("壞掉的值", forKey: key)
        #expect(Settings.chatFrequency == .normal)
    }

    @Test("50 句的詞庫，同一句至少隔 37 句才會再出現，而且每句都輪得到") func noRepeat() {
        let quotes = (0..<50).map(String.init)
        var recent: [String] = [], said: [String] = []
        for _ in 0..<2000 {
            let q = QuoteStore.pick(from: quotes, recent: &recent)!
            #expect(!said.suffix(37).contains(q))
            said.append(q)
        }
        #expect(Set(said).count == 50)
    }

    @Test("嘲諷模式約八成嘲諷、兩成電影台詞；沒開就不嘲諷") func roastShare() {
        let rolls = (0..<100).map { (Double($0) + 0.5) / 100 }
        #expect(rolls.filter { Chatter.shouldRoast(enabled: true, roll: $0) }.count == 80)
        #expect(!rolls.contains { Chatter.shouldRoast(enabled: false, roll: $0) })
    }

    @Test("詞庫很小、有重複句或是空的，也能正常運作") func smallLists() {
        var recent: [String] = []
        #expect(QuoteStore.pick(from: [], recent: &recent) == nil)
        for _ in 0..<5 { #expect(QuoteStore.pick(from: ["甲"], recent: &recent) == "甲") }
        var last: String?
        for _ in 0..<20 {
            let q = QuoteStore.pick(from: ["甲", "乙", "乙"], recent: &recent)
            #expect(q != nil && q != last)
            last = q
        }
    }

    @Test("台詞檔改過後，已刪除的句子不影響挑選") func editedList() {
        var recent = ["舊1", "舊2", "甲"]
        #expect(QuoteStore.pick(from: ["甲", "乙"], recent: &recent) == "乙")
        #expect(recent == ["甲", "乙"])
    }
}
