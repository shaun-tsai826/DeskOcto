import Testing
@testable import DeskOcto

@Suite struct ChocolateFrogTests {
    @Test("每個動作都不會被畫布邊緣切到，眼睛都找得到") func fits() {
        let n = PixelFrame.size
        for squash in [0.75, 1, 1.35] {
            for leg in 3...8 {
                for phase in [0, 1.57, 3.2] {
                    for (wave, reach) in [(0, false), (1, false), (-1, false), (0, true)] {
                        // 揮手和只露手的時候，身形固定是待機的樣子（見 PetController.pose）
                        if reach || wave != 0, squash != 1 || leg != 5 { continue }
                        var p = Pose()
                        p.squash = squash; p.legLen = leg; p.legPhase = phase; p.legAmp = 1.3
                        p.wave = wave; p.wavePhase = phase; p.reach = reach
                        let f = ChocolateFrog().render(p)
                        #expect(f.eyeRow > 0 && f.bodyTop > 0)
                        // 最外圈如果有顏色，就代表圖案碰到邊界，可能被切掉
                        let sides = (0..<n).contains { f.isOpaque(x: 0, y: $0) || f.isOpaque(x: n - 1, y: $0) || f.isOpaque(x: $0, y: 0) }
                        #expect(!sides, "squash \(squash) leg \(leg) phase \(phase) wave \(wave) reach \(reach)")
                    }
                }
            }
        }
    }
}
