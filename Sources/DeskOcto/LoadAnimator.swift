import AppKit

/// 伸縮動畫的計算：CPU 越忙，伸縮越快。不碰畫面，所以可以直接測試。
struct LoadAnimation {
    static let frameCount = 17
    private static let stretched = 0.78, squashed = 1.28   // Pose.squash 的範圍
    private static let slowest = 3.0, fastest = 0.4        // 一次伸縮幾秒

    private(set) var phase = 0.0   // 0～1，走到一次伸縮的哪裡
    private(set) var load = 0.0    // 目前用來決定速度的使用率，會慢慢靠近真正的數字

    /// 一次伸縮要幾秒。
    static func period(load: Double) -> Double { slowest * pow(fastest / slowest, min(100, max(0, load)) / 100) }

    static func squash(frame: Int) -> Double {
        stretched * pow(squashed / stretched, Double(frame) / Double(frameCount - 1))
    }

    /// 用累加的方式前進，速度改變時會從現在的位置接著走，不會跳格。
    mutating func advance(by seconds: Double, target: Double) {
        let dt = min(0.2, max(0, seconds))   // 睡醒後隔了很久，也只前進一小步
        load += (target - load) * min(1, dt * 2)
        phase = (phase + dt / Self.period(load: load)).truncatingRemainder(dividingBy: 1)
    }

    /// 現在該顯示第幾格：0 最長，最後一格最扁。
    var frame: Int { Int((Double(Self.frameCount - 1) * (1 - cos(phase * 2 * .pi)) / 2).rounded()) }
}

/// 一種寵物的所有選單列圖示，事先畫好重複使用。
struct IconFrames {
    static let poses: [Pose] = [Pose()] + (0..<LoadAnimation.frameCount).map {
        var p = Pose()
        p.squash = LoadAnimation.squash(frame: $0)
        p.legAmp = 0.3
        return p
    }

    let crop: CGRect        // 整個伸縮過程用到的範圍，每一格都裁同樣大小，圖示寬度才不會變
    let still: NSImage      // 靜止姿勢
    let images: [NSImage]

    init(species: Species, style: IconStyle = .color) {
        if style == .mono, let icon = MonoIcon.all[species.id] {
            let drawn = MonoIcon.levels.map(icon.image)
            crop = CGRect(x: 0, y: 0, width: MonoIcon.width, height: MonoIcon.height)
            still = drawn[drawn.count / 2]
            // 沿用同樣的格數，相鄰幾格共用一張圖，速度計算就不必分兩套
            images = (0..<LoadAnimation.frameCount).map {
                drawn[Int((Double($0) / Double(LoadAnimation.frameCount - 1) * Double(drawn.count - 1)).rounded())]
            }
            return
        }
        let frames = Self.poses.map(species.render)
        let s = PixelFrame.size
        var box = CGRect.null
        for f in frames {
            for y in 0..<s { for x in 0..<s where f.isOpaque(x: x, y: y) {
                box = box.union(CGRect(x: x, y: y, width: 1, height: 1))
            } }
        }
        crop = box
        let scale = min(0.9, 18 / box.height)
        let size = NSSize(width: box.width * scale, height: box.height * scale)
        let all = frames.map { f -> NSImage in
            guard let cg = f.makeImage()?.cropping(to: box) else { return NSImage(size: size) }
            return NSImage(cgImage: cg, size: size)
        }
        still = all[0]
        images = Array(all.dropFirst())
    }
}

/// 播放選單列圖示的伸縮動畫。
final class LoadAnimator {
    var onFrame: ((NSImage) -> Void)?
    var load = 0.0          // 最新的 CPU 使用率
    private(set) var frames: IconFrames

    private var animation = LoadAnimation()
    private var timer: Timer?
    private var lastTime = 0.0
    private var shown: NSImage?
    private var species: Species
    private var style: IconStyle

    init(species: Species, style: IconStyle = .color) {
        self.species = species
        self.style = style
        frames = IconFrames(species: species, style: style)
    }

    func setSpecies(_ species: Species) {
        self.species = species
        reload()
    }

    func setStyle(_ style: IconStyle) {
        self.style = style
        reload()
    }

    private func reload() {
        frames = IconFrames(species: species, style: style)
        shown = nil
        timer == nil ? onFrame?(frames.still) : show()
    }

    /// 系統的「減少動態效果」優先於 App 自己的開關。
    static func shouldRun(enabled: Bool, reduceMotion: Bool) -> Bool { enabled && !reduceMotion }

    /// 開始伸縮，或停在靜止姿勢。
    func setRunning(_ on: Bool) { on ? start() : stop() }

    private func stop() {
        timer?.invalidate()
        timer = nil
        shown = nil
        onFrame?(frames.still)
    }

    private func start() {
        guard timer == nil else { return }
        lastTime = ProcessInfo.processInfo.systemUptime
        show()
        scheduleNext()
    }

    private func scheduleNext() {
        // 慢的時候少更新幾次，比較省電
        let interval = min(0.1, max(1.0 / 24, LoadAnimation.period(load: animation.load) / 20))
        let t = Timer(timeInterval: interval, repeats: false) { [weak self] _ in self?.tick() }
        t.tolerance = interval / 10
        RunLoop.main.add(t, forMode: .common)   // 選單開著時也繼續動
        timer = t
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        animation.advance(by: now - lastTime, target: load)
        lastTime = now
        show()
        scheduleNext()
    }

    /// 和上次同一張圖就不更新畫面。
    private func show() {
        let image = frames.images[animation.frame]
        guard image !== shown else { return }
        shown = image
        onFrame?(image)
    }
}
