import AppKit
import SpriteKit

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

final class PetScene: SKScene {
    var onUpdate: ((Double) -> Void)?
    private var last: TimeInterval?

    override func update(_ currentTime: TimeInterval) {
        let dt = last.map { min(currentTime - $0, 0.1) } ?? 0
        last = currentTime
        onUpdate?(dt)
    }
}

/// 分辨「點擊」和「拖曳」。
final class PetView: SKView {
    weak var controller: PetController?
    private var downAt: CGPoint?
    private var grabOffset = CGPoint.zero
    private var dragging = false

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
