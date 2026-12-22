import AppKit
import Testing
@testable import DeskOcto

@Suite(.serialized) struct AnimationSwitchTests {
    private let key = "loadAnimation"

    @Test("9.1 第一次使用時預設開啟；9.3 開關狀態會記住") func setting() {
        let old = UserDefaults.standard.object(forKey: key)
        defer { UserDefaults.standard.set(old, forKey: key) }
        UserDefaults.standard.removeObject(forKey: key)
        #expect(Settings.loadAnimationEnabled)
        Settings.loadAnimationEnabled = false
        #expect(!Settings.loadAnimationEnabled)
        #expect(UserDefaults.standard.object(forKey: key) as? Bool == false)
        Settings.loadAnimationEnabled = true
        #expect(Settings.loadAnimationEnabled)
    }

    @Test("9.4 系統開啟「減少動態效果」時，即使開關是開的也不動") func rule() {
        #expect(LoadAnimator.shouldRun(enabled: true, reduceMotion: false))
        #expect(!LoadAnimator.shouldRun(enabled: true, reduceMotion: true))
        #expect(!LoadAnimator.shouldRun(enabled: false, reduceMotion: false))
        #expect(!LoadAnimator.shouldRun(enabled: false, reduceMotion: true))
    }

    @Test("9.2 關閉後立刻回到靜止姿勢，再打開會繼續動") func stopAndResume() {
        let a = LoadAnimator(species: Octopus())
        var last: NSImage?
        a.onFrame = { last = $0 }
        a.setRunning(true)
        #expect(a.frames.images.contains { $0 === last })
        a.setRunning(false)
        #expect(last === a.frames.still)
        a.setRunning(true)
        #expect(a.frames.images.contains { $0 === last })
        a.setRunning(false)
    }

    @Test("9.2 關閉時換寵物，顯示新寵物的靜止姿勢") func changePetWhileStopped() {
        let a = LoadAnimator(species: Octopus())
        var last: NSImage?
        a.onFrame = { last = $0 }
        a.setSpecies(Cat())
        #expect(last === a.frames.still)
    }
}
