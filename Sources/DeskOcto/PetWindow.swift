import AppKit

/// 透明、無邊框、浮在最上層、不會搶走焦點的面板；可以超出螢幕邊界。
final class PetPanel: NSPanel {
    init(size: CGSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
    }

    // macOS 預設會把視窗推回螢幕內；不限制，章魚才能躲到畫面外。
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// 多久更新一次畫面。身體的動畫每秒只有 12 格，站著不動時沒必要更快。
enum FramePace {
    case still, moving    // 站著或躲著、走動或掉落

    static let poseRate = 12.0
    private static let latest = 1.0 / 120

    /// 距離下一次更新幾秒。`t` 是動畫時鐘；`mouseNear` 時要更快判斷滑鼠有沒有碰到寵物。
    func delay(at t: Double, mouseNear: Bool) -> Double {
        switch self {
        case .moving: return 1.0 / 60
        case .still:
            if mouseNear { return 1.0 / 30 }
            // 對準下一格動畫的時間點，才不會漏格或重複
            let next = (floor(t * Self.poseRate) + 1) / Self.poseRate - t
            return max(Self.latest, next + 0.001)
        }
    }
}

/// 顯示寵物的圖，並分辨「點擊」和「拖曳」。
/// 直接用圖層顯示，不經過 SpriteKit：畫面沒變時，系統就不必重畫。
final class PetView: NSView {
    weak var controller: PetController?
    private var downAt: CGPoint?
    private var grabOffset = CGPoint.zero
    private var dragging = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        let l = CALayer()
        l.magnificationFilter = .nearest     // 放大時保持像素的銳利邊緣
        l.contentsGravity = .resize
        layer = l
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError() }

    func show(_ image: CGImage) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)   // 直接換圖，不要淡入淡出
        layer?.contents = image
        CATransaction.commit()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        let m = NSEvent.mouseLocation
        downAt = m
        let o = window?.frame.origin ?? .zero
        grabOffset = CGPoint(x: m.x - o.x, y: m.y - o.y)
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = downAt else { return }
        let m = NSEvent.mouseLocation
        if !dragging, hypot(m.x - start.x, m.y - start.y) > 4 {
            dragging = true
            controller?.beginDrag()
        }
        if dragging { controller?.drag(to: CGPoint(x: m.x - grabOffset.x, y: m.y - grabOffset.y)) }
    }

    override func mouseUp(with event: NSEvent) {
        if dragging { controller?.endDrag() } else if downAt != nil { controller?.handleClick() }
        downAt = nil
        dragging = false
    }
}
