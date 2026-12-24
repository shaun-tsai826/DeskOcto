import AppKit

enum Edge: CaseIterable { case left, right, bottom, top }

/// 躲起來時露出什麼：眼睛，或只有觸手。
enum PeekStyle: CaseIterable { case eye, reach }

private enum Mode {
    case idle(until: Double)
    case walk(targetX: CGFloat)
    case wave(until: Double)
    case sleep(until: Double)
    case dragging
    case falling(vy: CGFloat)
    case landing(until: Double)
    case sneakWalk(edge: Edge, style: PeekStyle, targetX: CGFloat)   // 走向要躲的位置下方
    case sneakIn(edge: Edge, style: PeekStyle, target: CGPoint)      // 鑽進邊緣；往上時用游的
    case peeking(edge: Edge, style: PeekStyle, until: Double)        // 探頭中，等你來找
    case found(edge: Edge, until: Double)                            // 被找到了！
    case emerging(edge: Edge, target: CGPoint)                       // 從邊緣出來
    case menu
}

/// 寵物的大腦：狀態機、移動、動畫、捉迷藏。
final class PetController {
    private static let N = CGFloat(PixelFrame.size)
    private static let swimCycle = 0.9     // 游泳一縮一放的週期（秒）
    /// 開發用：`--quick-hide` 讓牠很快就躲、躲一下就出來，方便檢查位置。
    private static let quickHide = CommandLine.arguments.contains("--quick-hide")

    private(set) var scale: CGFloat
    private(set) var species: Species
    private var size: CGSize { CGSize(width: Self.N * scale, height: Self.N * scale) }

    private let window: PetPanel
    private let view: PetView
    private let store: LauncherStore
    private let ring = LauncherRing()
    private let bubble = SpeechBubble()
    private var pendingSpeech: String?            // 要等牠出來、落地後才說的話

    private var origin: CGPoint
    private var mode: Mode = .falling(vy: 0)
    private var modeStart: Double = 0
    private var t: Double = 0
    private var facing = 1
    private var swimming = false
    private var rollAngle = 0.0                   // 貓狗縮成球滾動的角度
    private var showingBall = false               // 上一格是不是球
    private var morphStart = -10.0                // 球和坐姿互換的過渡動畫開始時間
    private var morphToBall = false
    private static let morphTime = 0.25
    private var awakeSince: Double = 0
    private var nextHideAt: Double = PetController.quickHide ? 3 : 25   // 開啟後約 25 秒第一次躲
    private var lastAnim: Double = -1
    private var frame: PixelFrame
    private var timer: Timer?
    private var lastTick = ProcessInfo.processInfo.systemUptime
    private var placed: CGPoint?                  // 視窗目前的位置
    private var ignoresMouse: Bool?               // 視窗目前是否讓點擊穿過去
    private var eyeEdge = 28                      // 露眼睛時，從這一列以下藏起來
    private var reachEdge = 19                    // 只露觸手時，從這一列以下藏起來
    private(set) var foundCount = 0

    /// 環形選單要求新增 App 時呼叫（由 StatusMenu 接上）。
    var onRequestAddApp: (() -> Void)?
    /// 換寵物時呼叫，讓選單列圖示跟著換。
    var onSpeciesChange: (() -> Void)?

    init(store: LauncherStore) {
        self.store = store
        scale = Settings.scale
        species = Pets.find(Settings.speciesID)
        let sz = CGSize(width: Self.N * scale, height: Self.N * scale)
        window = PetPanel(size: sz)
        view = PetView(frame: NSRect(origin: .zero, size: sz))
        frame = species.render(Pose())
        let vf = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        origin = CGPoint(x: vf.midX - sz.width / 2, y: vf.maxY - sz.height)

        window.contentView = view
        view.controller = self
        place()
        if let img = frame.makeImage() { view.show(img) }
        window.orderFrontRegardless()
        refreshMeta()
        // 螢幕關掉時沒有人在看，先停下來
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.timer?.invalidate()
        }
        center.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.scheduleNext()
        }
        scheduleNext()
    }

    // MARK: - 外部操作

    func handleClick() {
        switch mode {
        case .sneakIn(let e, _, _), .peeking(let e, _, _):
            ring.close()
            foundCount += 1
            setMode(.found(edge: e, until: t + 0.9))
        case .found, .emerging:
            break
        case .menu:
            ring.close()
        default:
            openMenu()
        }
    }

    func beginDrag() { ring.close(); setMode(.dragging) }
    func drag(to p: CGPoint) { origin = p; place() }
    func endDrag() { setMode(.falling(vy: 0)) }

    /// 從主螢幕上方掉下來。
    func bringBack() {
        ring.close()
        let vf = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        origin = CGPoint(x: vf.midX - size.width / 2, y: vf.maxY - size.height)
        nextHideAt = t + 60
        setMode(.falling(vy: 0))
    }

    func hideNow() {
        if let e = validEdges().randomElement() { startHide(e) }
    }

    func setScale(_ s: CGFloat) {
        guard s != scale else { return }
        ring.close()
        let centerX = origin.x + size.width / 2
        scale = s
        Settings.scale = s
        window.setContentSize(size)
        view.frame = NSRect(origin: .zero, size: size)
        origin.x = centerX - size.width / 2
        lastAnim = -1
        settle()
    }

    func setSpecies(_ sp: Species) {
        ring.close()
        species = sp
        Settings.speciesID = sp.id
        showingBall = false
        refreshMeta()
        lastAnim = -1
        onSpeciesChange?()
        settle()
    }

    /// 換大小或換寵物時，中斷躲藏，掉回地面。
    private func settle() {
        if case .dragging = mode { return }
        let vf = screen.visibleFrame
        origin.y = min(origin.y, vf.maxY - size.height)
        setMode(.falling(vy: 0))
    }

    /// 每種寵物的眼睛、頭頂位置不同，躲藏時要對齊的那一列也不同。
    private func refreshMeta() {
        let f = species.render(Pose())
        eyeEdge = f.eyeRow + 2
        reachEdge = f.bodyTop
    }

    // MARK: - 每一幀

    private var pace: FramePace {
        switch mode {
        case .falling, .walk, .sneakWalk, .sneakIn, .emerging: return .moving
        case .idle, .wave, .sleep, .dragging, .landing, .peeking, .found, .menu: return .still
        }
    }

    private func scheduleNext() {
        timer?.invalidate()
        let delay = pace.delay(at: t, mouseNear: window.frame.contains(NSEvent.mouseLocation))
        let next = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            guard let self else { return }
            let now = ProcessInfo.processInfo.systemUptime
            let dt = min(now - self.lastTick, 0.2)
            self.lastTick = now
            self.tick(dt)
            self.scheduleNext()
        }
        RunLoop.main.add(next, forMode: .common)   // 選單開著時也繼續動
        timer = next
    }

    /// 位置有變才移動視窗；每次移動都會讓系統的視窗管理跟著忙。
    private func place() {
        guard placed != origin else { return }
        placed = origin
        window.setFrameOrigin(origin)
    }

    private func tick(_ dt: Double) {
        t += dt
        let before = origin
        let vf = screen.visibleFrame
        let floorY = vf.minY
        let minX = vf.minX - 8 * scale
        let maxX = vf.maxX - size.width + 8 * scale
        swimming = false

        switch mode {
        case .idle(let until), .wave(let until):
            if t >= until { chooseNext() }
        case .walk(let tx):
            origin.y = floorY
            if step(toward: CGPoint(x: tx, y: floorY), speed: 70, dt) { rest() }
        case .sleep(let until):
            if t >= until { awakeSince = t; rest() }
        case .dragging, .menu:
            break
        case .falling(var vy):
            vy -= 2200 * CGFloat(dt)
            origin.y += vy * CGFloat(dt)
            origin.x = min(max(origin.x, minX), maxX)
            if origin.y <= floorY {
                origin.y = floorY
                setMode(.landing(until: t + 0.3))
            } else {
                mode = .falling(vy: vy)
            }
        case .landing(let until):
            if t >= until { rest() }
        case .sneakWalk(let e, let st, let tx):
            origin.y = floorY
            if step(toward: CGPoint(x: tx, y: floorY), speed: 95, dt) {
                setMode(.sneakIn(edge: e, style: st, target: hideSpot(e, st, vf: vf)))
            }
        case .sneakIn(let e, let st, let target):
            let speed: CGFloat
            if target.y > origin.y + 2 && species.rollsWhenMoving {
                speed = 120                                // 貓狗：滾上去
            } else if target.y > origin.y + 2 {
                // 像章魚一樣游：收縮時猛推一下，接著慢慢滑行
                swimming = true
                let phase = fmod(t - modeStart, Self.swimCycle) / Self.swimCycle
                speed = 40 + 240 * CGFloat(exp(-phase * 3.5))
            } else {
                speed = e == .bottom ? 40 : 110
            }
            if step(toward: target, speed: speed, dt) {
                setMode(.peeking(edge: e, style: st, until: t + (Self.quickHide ? 6 : .random(in: 45...90))))
            }
        case .peeking(let e, _, let until):
            if t >= until { emerge(e, vf: vf) }      // 太久沒人找，自己出來
        case .found(let e, let until):
            if t >= until { emerge(e, vf: vf) }
        case .emerging(let e, let target):
            if step(toward: target, speed: 180, dt) {
                nextHideAt = t + (Self.quickHide ? 1 : .random(in: 60...120))
                if e == .bottom { rest() } else { setMode(.falling(vy: 0)) }
            }
        }

        if !NSScreen.screens.contains(where: { $0.frame.intersects(window.frame) }) {
            bringBack()   // 螢幕拔掉或解析度改變時，把牠找回來
        }
        updateSpeech(vf: vf)
        updateRoll(from: before)
        place()
        updateAnimation()
        updateMouseThrough()
    }

    private func chooseNext() {
        let r = Double.random(in: 0..<1)
        let vf = screen.visibleFrame
        let busyTalking = bubble.isShowing || pendingSpeech != nil
        if !busyTalking, t >= nextHideAt, r < (Self.quickHide ? 1 : 0.5), let e = validEdges().randomElement() { startHide(e); return }
        if t - awakeSince > 150, r < 0.2 { setMode(.sleep(until: t + .random(in: 12...25))); return }
        if r < 0.2 { facing = Bool.random() ? 1 : -1; setMode(.wave(until: t + 1.6)); return }
        if r < 0.85 {
            let tx = CGFloat.random(in: (vf.minX - 8 * scale)...(vf.maxX - size.width + 8 * scale))
            setMode(.walk(targetX: tx))
            return
        }
        rest()
    }

    private func rest() { setMode(.idle(until: t + .random(in: 1.5...4))) }

    private func openMenu() {
        awakeSince = t
        setMode(.menu)
        var entries = store.items.map { item in
            RingEntry(title: item.name, icon: Launcher.icon(for: item)) { Launcher.open(item) }
        }
        if entries.isEmpty {
            let config = NSImage.SymbolConfiguration(pointSize: 40, weight: .regular)
                .applying(NSImage.SymbolConfiguration(paletteColors: [.white, .systemPink]))
            let plus = NSImage(systemSymbolName: "plus.circle.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(config) ?? NSImage()
            entries = [RingEntry(title: Strings.ringAdd, icon: plus) { [weak self] in self?.onRequestAddApp?() }]
        }
        let center = CGPoint(x: origin.x + 18 * scale, y: origin.y + 10 * scale)
        ring.show(entries: entries, center: center, screenFrame: screen.visibleFrame, below: window) { [weak self] in
            guard let self else { return }
            if case .menu = self.mode { self.rest() }
        }
    }

    // MARK: - 說話

    /// 讓寵物說一句話。urgent（行程提醒）時，躲著會先出來、睡著會先醒；
    /// 不急的話，牠在忙就回傳 false，讓呼叫的人晚點再試。
    @discardableResult
    func say(_ text: String, urgent: Bool) -> Bool {
        switch mode {
        case .idle, .walk, .wave, .landing, .sneakWalk:
            speak(text)
        case .sleep:
            guard urgent else { return false }
            awakeSince = t
            rest()
            speak(text)
        case .sneakIn(let e, _, _), .peeking(let e, _, _):
            guard urgent else { return false }
            pendingSpeech = text
            nextHideAt = t + 60
            emerge(e, vf: screen.visibleFrame)
        case .menu, .dragging, .falling, .found, .emerging:
            guard urgent else { return false }
            pendingSpeech = text
        }
        return true
    }

    var canSpeakNow: Bool {
        switch mode {
        case .idle, .walk, .wave, .landing, .sneakWalk: return true
        default: return false
        }
    }

    /// 對話框跟著頭頂走；鑽進邊緣或打開選單時先收起來。
    private var bubbleAnchor: CGPoint {
        CGPoint(x: origin.x + 18 * scale, y: origin.y + CGFloat(PixelFrame.size - reachEdge) * scale + 2)
    }

    private func speak(_ text: String) {
        bubble.show(text, anchor: bubbleAnchor, screen: screen.visibleFrame)
        if case .idle = mode { setMode(.wave(until: t + 1.6)) }
    }

    private func updateSpeech(vf: CGRect) {
        if let text = pendingSpeech, canSpeakNow {
            pendingSpeech = nil
            speak(text)
        }
        guard bubble.isShowing else { return }
        switch mode {
        case .sneakIn, .peeking, .menu: bubble.hide()
        default: bubble.move(to: bubbleAnchor, screen: vf)
        }
    }

    // MARK: - 捉迷藏

    private func startHide(_ e: Edge) {
        ring.close()
        let st = PeekStyle.allCases.randomElement()!
        let vf = screen.visibleFrame
        let tx: CGFloat
        switch e {
        case .left: tx = vf.minX - 8 * scale
        case .right: tx = vf.maxX - size.width + 8 * scale
        case .bottom, .top: tx = .random(in: vf.minX...(vf.maxX - size.width))
        }
        setMode(.sneakWalk(edge: e, style: st, targetX: tx))
    }

    /// 躲好的位置：讓螢幕邊緣剛好切在眼睛下方，或身體頂端（只露觸手）。
    private func hideSpot(_ e: Edge, _ st: PeekStyle, vf: CGRect) -> CGPoint {
        let s = scale, N = Self.N
        let E = CGFloat(eyeEdge), R = CGFloat(reachEdge)
        let y = CGFloat.random(in: vf.minY...max(vf.minY, vf.maxY - size.height))
        let x = origin.x
        switch (e, st) {
        case (.left, .eye): return CGPoint(x: vf.minX - 16 * s, y: y)          // 半個身子＋一隻眼
        case (.right, .eye): return CGPoint(x: vf.maxX - (N - 16) * s, y: y)
        case (.left, .reach): return CGPoint(x: vf.minX - (N - R) * s, y: y)
        case (.right, .reach): return CGPoint(x: vf.maxX - R * s, y: y)
        case (.bottom, .eye): return CGPoint(x: x, y: vf.minY - (N - E) * s)
        case (.bottom, .reach): return CGPoint(x: x, y: vf.minY - (N - R) * s)
        case (.top, .eye): return CGPoint(x: x, y: vf.maxY - E * s)            // 倒掛在選單列下
        case (.top, .reach): return CGPoint(x: x, y: vf.maxY - R * s)
        }
    }

    /// 躲藏時畫面要轉幾個 90°（觸手要朝畫面內伸）。
    private func peekTurns(_ e: Edge, _ st: PeekStyle) -> Int {
        switch (e, st) {
        case (.top, _): return 2
        case (.left, .reach): return 1
        case (.right, .reach): return 3
        default: return 0
        }
    }

    private func emerge(_ e: Edge, vf: CGRect) {
        let s = scale
        let target: CGPoint
        switch e {
        case .left: target = CGPoint(x: vf.minX - 4 * s, y: origin.y)
        case .right: target = CGPoint(x: vf.maxX - size.width + 4 * s, y: origin.y)
        case .bottom: target = CGPoint(x: origin.x, y: vf.minY)
        case .top: target = CGPoint(x: origin.x, y: vf.maxY - size.height)
        }
        setMode(.emerging(edge: e, target: target))
    }

    /// 只躲在「外側」的邊緣；旁邊接著另一台螢幕的那一邊不算。
    private func validEdges() -> [Edge] {
        let f = screen.frame
        let others = NSScreen.screens.filter { $0 != screen }.map(\.frame)
        func overlapY(_ o: CGRect) -> Bool { o.maxY > f.minY && o.minY < f.maxY }
        func overlapX(_ o: CGRect) -> Bool { o.maxX > f.minX && o.minX < f.maxX }
        return Edge.allCases.filter { e in
            !others.contains { o in
                switch e {
                case .left: return abs(o.maxX - f.minX) < 2 && overlapY(o)
                case .right: return abs(o.minX - f.maxX) < 2 && overlapY(o)
                case .bottom: return abs(o.maxY - f.minY) < 2 && overlapX(o)
                case .top: return abs(o.minY - f.maxY) < 2 && overlapX(o)
                }
            }
        }
    }

    // MARK: - 小工具

    private var screen: NSScreen {
        let c = CGPoint(x: origin.x + size.width / 2, y: origin.y + size.height / 2)
        return NSScreen.screens.first { $0.frame.contains(c) } ?? NSScreen.main ?? NSScreen.screens[0]
    }

    private func setMode(_ m: Mode) { mode = m; modeStart = t }

    /// 往目標移動，到達時回傳 true。
    private func step(toward target: CGPoint, speed: CGFloat, _ dt: Double) -> Bool {
        let dx = target.x - origin.x, dy = target.y - origin.y
        let d = hypot(dx, dy)
        let s = speed * CGFloat(dt)
        if abs(dx) > 0.5 { facing = dx > 0 ? 1 : -1 }
        if d <= s { origin = target; return true }
        origin.x += dx / d * s
        origin.y += dy / d * s
        return false
    }

    // MARK: - 動畫

    /// 依移動的距離轉動球：地上往右滾是順時針；爬左牆往上是順時針、爬右牆往上是逆時針。
    private func updateRoll(from before: CGPoint) {
        guard species.rollsWhenMoving else { return }
        let dx = Double(origin.x - before.x), dy = Double(origin.y - before.y)
        var dist = dx
        if case .sneakIn(let e, _, _) = mode, abs(dy) > abs(dx) {
            switch e {
            case .left: dist = dy
            case .right: dist = -dy
            case .top: dist = Double(facing) * abs(dy)
            case .bottom: dist = 0
            }
        }
        rollAngle += dist / (Ball.radius * Double(scale))
    }

    private func updateAnimation() {
        let a = floor(t * 12) / 12          // 每秒 12 格，保留像素動畫的頓挫感
        guard a != lastAnim else { return }
        lastAnim = a
        var turns = 0
        if case .peeking(let e, let st, _) = mode { turns = peekTurns(e, st) }
        var pz = pose(at: a)
        if species.rollsWhenMoving { pz = morph(pz) }
        let next = species.render(pz).rotated(turns)
        // 和上一格一模一樣就不必更新畫面
        guard next.pixels != frame.pixels || next.palette != frame.palette else { return }
        frame = next
        if let img = frame.makeImage() { view.show(img) }
    }

    /// 球和坐姿互換時插入過渡：坐姿 → 蹲低 → 正面的球 → 開始滾（展開時反過來）。
    private func morph(_ target: Pose) -> Pose {
        let isBall = target.roll != nil
        if isBall != showingBall {
            showingBall = isBall
            morphToBall = isBall
            morphStart = t
            if isBall { rollAngle = 0 }           // 從正面開始滾，接得上過渡的最後一格
        }
        let k = (t - morphStart) / Self.morphTime
        guard k >= 0, k < 1 else { return target }
        var p = Pose()
        if morphToBall == (k >= 0.5) {
            p.roll = 0                           // 縮好的球，臉朝前
        } else {
            p.squash = 1.25; p.legLen = 3; p.eyes = .closed   // 蹲低
        }
        return p
    }

    private func pose(at a: Double) -> Pose {
        var p = Pose()
        let mt = max(0, a - modeStart)
        let blink = fmod(a, 3.7) < 0.12
        func idleBase() {
            p.squash = 1 + 0.04 * sin(a * 2.4)
            p.legPhase = a * 2
            p.legAmp = 0.6
            p.eyes = blink ? .closed : .open
        }
        func walkBase(_ speed: Double) {
            p.squash = 1 + 0.07 * sin(a * speed)
            p.legPhase = a * speed
            p.legAmp = 1.3
            p.look = facing
            p.eyes = blink ? .closed : .open
        }
        switch mode {
        case .idle:
            idleBase()
        case .walk, .sneakWalk, .emerging:
            walkBase(10)
            if species.rollsWhenMoving { p.roll = rollAngle }
        case .sneakIn(let e, _, _) where species.rollsWhenMoving && e != .bottom:
            p.roll = rollAngle
        case .sneakIn:
            if swimming {
                // 推進時身體拉長、觸手收攏拖在後面；之後觸手張開、身體回圓
                let k = sin(fmod(mt, Self.swimCycle) / Self.swimCycle * Double.pi)
                p.squash = 0.75 + 0.35 * k
                p.legSpread = -1.4 + 3.6 * k
                p.legLen = 8 - Int((3 * k).rounded())
                p.legAmp = 0.3
                p.legPhase = a * 3
                p.eyes = blink ? .closed : .open
            } else {
                walkBase(14)
            }
        case .wave:
            idleBase(); p.wave = facing; p.wavePhase = a * 9
        case .menu:
            idleBase(); p.wave = 1; p.wavePhase = a * 7; p.eyes = .open
        case .sleep:
            p.squash = 1.28 + 0.03 * sin(a * 1.3)
            p.legLen = 3; p.legAmp = 0.25; p.legPhase = a
            p.eyes = .closed; p.zzz = true; p.zzzPhase = a
        case .dragging:
            p.squash = 0.78; p.legLen = 7; p.legPhase = a * 3; p.legAmp = 0.9; p.eyes = .wide
        case .falling:
            p.squash = 0.86; p.legLen = 6; p.legPhase = a * 14; p.legAmp = 1.6; p.eyes = .wide
        case .landing:
            let k = min(mt / 0.3, 1)
            p.squash = 1.35 - 0.35 * k; p.legLen = 4
            p.eyes = k < 0.5 ? .closed : .open
        case .peeking(let e, let st, _):
            idleBase()
            if st == .reach {
                p.reach = true
                p.wavePhase = a * 3
            } else {
                switch e {
                case .left: p.look = 1
                case .right: p.look = -1
                case .bottom, .top: p.look = max(-1, min(1, Int((sin(a * 0.8) * 1.4).rounded())))
                }
                if e == .left || e == .right, fmod(mt, 7) > 5.2 { p.wave = p.look; p.wavePhase = a * 9 }
            }
        case .found:
            p.squash = 0.86; p.legLen = 6; p.legAmp = 1.5; p.legPhase = a * 15
            p.eyes = .wide; p.exclaim = true
        }
        return p
    }

    /// 只有滑鼠在寵物的像素上時才接收點擊，旁邊透明的地方讓點擊穿過去。
    private func updateMouseThrough() {
        if case .dragging = mode { setIgnoresMouse(false); return }
        let m = NSEvent.mouseLocation
        let f = window.frame
        let gx = Int(floor((m.x - f.minX) / scale))
        let gy = Int(floor((f.maxY - m.y) / scale))
        setIgnoresMouse(!frame.isOpaque(x: gx, y: gy))
    }

    private func setIgnoresMouse(_ on: Bool) {
        guard ignoresMouse != on else { return }
        ignoresMouse = on
        window.ignoresMouseEvents = on
    }
}
