import Testing
@testable import DeskOcto

@Suite struct PanelAccentTests {
    @Test("1.7 每種寵物的強調色，在淺色和深色背景上都看得清楚") func contrast() {
        for sp in Pets.all {
            let a = PanelAccent(palette: sp.palette)
            #expect(a.light.contrast(with: PanelAccent.lightBackground) >= 3, "\(sp.id) 淺色")
            #expect(a.dark.contrast(with: PanelAccent.darkBackground) >= 3, "\(sp.id) 深色")
        }
    }

    @Test("1.7 每種寵物的顏色都不一樣") func distinct() {
        let all = Pets.all.map { PanelAccent(palette: $0.palette) }
        #expect(Set(all.map(\.light)).count == all.count)
        #expect(Set(all.map(\.dark)).count == all.count)
    }

    @Test("對比算法：黑白是 21，同色是 1") func contrastFormula() {
        #expect(abs(RGB(0xFFFFFF).contrast(with: RGB(0x000000)) - 21) < 0.01)
        #expect(RGB(0x336699).contrast(with: RGB(0x336699)) == 1)
    }

    @Test("極端的調色盤也會停下來，不會無限迴圈") func extremes() {
        let white = [UInt32](repeating: 0xFFFFFFFF, count: 10), black = [UInt32](repeating: 0x000000FF, count: 10)
        #expect(PanelAccent(palette: white).light.contrast(with: PanelAccent.lightBackground) >= 3)
        #expect(PanelAccent(palette: black).dark.contrast(with: PanelAccent.darkBackground) >= 3)
    }
}
