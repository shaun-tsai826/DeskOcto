import AppKit
import Testing
@testable import DeskOcto

@Suite(.serialized) struct MonoIconTests {
    @Test("六種寵物都有白色圖示，每個姿勢都放得進畫布、寬度一致") func artwork() {
        for sp in Pets.all {
            guard let icon = MonoIcon.all[sp.id] else { Issue.record("缺少 \(sp.id)"); continue }
            for level in MonoIcon.levels {
                let g = icon.grid(level: level)
                #expect(g.count == icon.rows.count + level, "\(sp.id) \(level)")
                #expect(g.count <= MonoIcon.height)
                #expect(Set(g.map(\.count)).count == 1, "\(sp.id) \(level)")
                #expect(g[0].count <= MonoIcon.width)
                #expect(g.joined().allSatisfy { "#.".contains($0) })
            }
        }
    }

    @Test("白色圖示是範本圖，大小固定，從拉長到壓扁共 5 張") func frames() {
        for sp in Pets.all {
            let f = IconFrames(species: sp, style: .mono)
            #expect(f.images.count == LoadAnimation.frameCount)
            #expect((f.images + [f.still]).allSatisfy { $0.isTemplate && $0.size == NSSize(width: 16, height: 17) })
            #expect(Set(f.images.map(ObjectIdentifier.init)).count == MonoIcon.levels.count)
            #expect(f.images.first !== f.images.last)
            #expect(!IconFrames(species: sp).still.isTemplate)
        }
    }

    @Test("換樣式馬上套用；停住時顯示新樣式的靜止姿勢，換寵物後樣式不變") func switching() {
        let a = LoadAnimator(species: Octopus())
        var last: NSImage?
        a.onFrame = { last = $0 }
        a.setStyle(.mono)
        #expect(last === a.frames.still && last?.isTemplate == true)
        a.setSpecies(Cat())
        #expect(last === a.frames.still && last?.isTemplate == true)
        a.setRunning(true)
        a.setStyle(.color)
        #expect(a.frames.images.contains { $0 === last } && last?.isTemplate == false)
        a.setRunning(false)
    }

    @Test("預設是彩色；樣式會記住；設定值看不懂時用彩色") func setting() {
        let key = "iconStyle", d = UserDefaults.standard, old = d.object(forKey: key)
        defer { d.set(old, forKey: key) }
        d.removeObject(forKey: key)
        #expect(Settings.iconStyle == .color)
        Settings.iconStyle = .mono
        #expect(d.string(forKey: key) == "mono" && Settings.iconStyle == .mono)
        d.set("???", forKey: key)
        #expect(Settings.iconStyle == .color)
    }
}
