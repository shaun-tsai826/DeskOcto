import Testing
@testable import DeskOcto

@Suite struct FramePaceTests {
    @Test("站著不動時每秒約更新 12 次，每一格動畫剛好更新一次") func still() {
        var t = 0.0, frames: [Int] = []
        while t < 10 {
            t += FramePace.still.delay(at: t, mouseNear: false)
            frames.append(Int((t * FramePace.poseRate).rounded(.down)))
        }
        #expect((119...121).contains(frames.count))
        #expect(zip(frames, frames.dropFirst()).allSatisfy { $1 == $0 + 1 })
    }

    @Test("移動和掉落時更新較快；滑鼠靠近時加快判斷") func moving() {
        #expect(FramePace.moving.delay(at: 0, mouseNear: false) == 1.0 / 60)
        #expect(FramePace.still.delay(at: 0, mouseNear: true) == 1.0 / 30)
    }
}
