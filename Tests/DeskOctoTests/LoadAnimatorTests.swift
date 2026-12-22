import Testing
@testable import DeskOcto

@Suite struct LoadAnimatorTests {
    @Test("8.2 0% 一次約 3 秒，100% 約 0.4 秒，越忙越快") func period() {
        #expect(abs(LoadAnimation.period(load: 0) - 3) < 0.001)
        #expect(abs(LoadAnimation.period(load: 100) - 0.4) < 0.001)
        let all = stride(from: 0.0, through: 100, by: 5).map(LoadAnimation.period)
        #expect(zip(all, all.dropFirst()).allSatisfy { $0 > $1 })
        #expect(LoadAnimation.period(load: -5) == LoadAnimation.period(load: 0))
        #expect(LoadAnimation.period(load: 130) == LoadAnimation.period(load: 100))
    }

    @Test("8.1 一個循環會從最長到最扁再回來") func fullCycle() {
        var a = LoadAnimation()
        var seen = Set<Int>()
        for _ in 0..<300 { a.advance(by: 0.01, target: 0); seen.insert(a.frame) }
        #expect(seen == Set(0..<LoadAnimation.frameCount))
        #expect(LoadAnimation.squash(frame: 0) == 0.78)
        #expect(abs(LoadAnimation.squash(frame: LoadAnimation.frameCount - 1) - 1.28) < 0.001)
    }

    @Test("8.3 使用率從 0% 跳到 100% 時，圖示不跳格") func continuity() {
        var a = LoadAnimation()
        for _ in 0..<100 { a.advance(by: 0.01, target: 0) }
        var last = a.frame
        for i in 0..<100 {
            a.advance(by: 0.01, target: 100)
            #expect(abs(a.frame - last) <= 2)
            if i == 0 { #expect(a.load < 5) }     // 逐漸變快，不是馬上變快
            last = a.frame
        }
        #expect(a.load > 80)
    }

    @Test("電腦睡醒後隔很久才更新，也只前進一小步") func longGap() {
        var a = LoadAnimation()
        a.advance(by: 3_600, target: 100)
        #expect(a.load <= 50)
        #expect((0..<1).contains(a.phase))
    }

    @Test("8.4、8.5 六種寵物都不被裁切，每一格大小相同") func framesFit() {
        for sp in Pets.all {
            let f = IconFrames(species: sp)
            #expect(f.images.count == LoadAnimation.frameCount)
            #expect(f.images.allSatisfy { $0.size == f.still.size })
            #expect(f.still.size.height <= 18 && f.still.size.width > 0)
            for pose in IconFrames.poses {
                let p = sp.render(pose)
                for y in 0..<PixelFrame.size {
                    for x in 0..<PixelFrame.size where p.isOpaque(x: x, y: y) {
                        #expect(f.crop.contains(.init(x: Double(x) + 0.5, y: Double(y) + 0.5)), "\(sp.id)")
                    }
                }
            }
        }
    }
}
