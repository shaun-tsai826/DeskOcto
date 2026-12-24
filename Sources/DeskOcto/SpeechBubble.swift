import AppKit

/// 寵物頭上的像素風對話框：白底深色粗框，下方的小尾巴指向寵物。點一下就關掉。
private final class BubbleView: NSView {
    static let pad = NSSize(width: 12, height: 8)
    static let tail: CGFloat = 8
    var tailX: CGFloat = 0
    var onClick: (() -> Void)?
    let label: NSTextField

    init(text: String) {
        label = NSTextField(wrappingLabelWithString: text)
        label.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        label.textColor = NSColor(calibratedRed: 0.23, green: 0.12, blue: 0.18, alpha: 1)
        label.preferredMaxLayoutWidth = 220
        label.isSelectable = false
        super.init(frame: .zero)
        let fit = label.fittingSize
        let size = NSSize(width: ceil(fit.width) + Self.pad.width * 2,
                          height: ceil(fit.height) + Self.pad.height * 2 + Self.tail)
        frame = NSRect(origin: .zero, size: size)
        label.frame = NSRect(x: Self.pad.width, y: Self.pad.height + Self.tail,
                             width: ceil(fit.width), height: ceil(fit.height))
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onClick?() }

    override func draw(_ dirtyRect: NSRect) {
        let box = NSRect(x: 1, y: Self.tail + 1, width: bounds.width - 2, height: bounds.height - Self.tail - 2)
        let path = NSBezierPath(roundedRect: box, xRadius: 6, yRadius: 6)
        let tx = min(max(tailX, 14), bounds.width - 14)
        let tailPath = NSBezierPath()
        tailPath.move(to: NSPoint(x: tx - 6, y: Self.tail + 2))
        tailPath.line(to: NSPoint(x: tx, y: 1))
        tailPath.line(to: NSPoint(x: tx + 6, y: Self.tail + 2))
        path.append(tailPath)
        NSColor.white.setFill()
        path.fill()
        NSColor(calibratedRed: 0.23, green: 0.12, blue: 0.18, alpha: 1).setStroke()
        path.lineWidth = 2
        path.stroke()
        NSColor.white.setFill()   // 蓋掉尾巴和框之間的那條線
        NSRect(x: tx - 4, y: Self.tail, width: 8, height: 3).fill()
    }
}

final class SpeechBubble {
    private var panel: PetPanel?
    private var view: BubbleView?
    private var hideAt: Date?
    var isShowing: Bool { panel != nil }

    /// anchor 是寵物頭頂的螢幕座標。
    func show(_ text: String, anchor: CGPoint, screen: CGRect) {
        hide()
        let v = BubbleView(text: text)
        v.onClick = { [weak self] in self?.hide() }
        let p = PetPanel(size: v.frame.size)
        p.contentView = v
        panel = p
        view = v
        // 依字數決定停留時間：3 秒起跳，最多 15 秒（長台詞要讀久一點）
        hideAt = Date().addingTimeInterval(min(15, 3 + Double(text.count) * 0.12))
        move(to: anchor, screen: screen)
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.15; p.animator().alphaValue = 1 }
    }

    func move(to anchor: CGPoint, screen: CGRect) {
        guard let p = panel, let v = view else { return }
        let w = p.frame.width, h = p.frame.height
        let x = min(max(anchor.x - w / 2, screen.minX + 4), screen.maxX - w - 4)
        let y = min(anchor.y + 2, screen.maxY - h - 2)
        let o = CGPoint(x: x, y: y)
        if p.frame.origin != o { p.setFrameOrigin(o) }
        if v.tailX != anchor.x - x { v.tailX = anchor.x - x; v.needsDisplay = true }
        if let h = hideAt, Date() >= h { hide() }
    }

    func hide() {
        panel?.orderOut(nil)
        panel = nil
        view = nil
        hideAt = nil
    }
}
