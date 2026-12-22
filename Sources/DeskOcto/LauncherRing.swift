import AppKit

private final class RingButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct RingEntry {
    var title: String
    var icon: NSImage
    var action: () -> Void
}

/// 點章魚時，在牠身邊冒出一圈圖示。
final class LauncherRing: NSObject {
    private var panel: PetPanel?
    private var monitor: Any?
    private var actions: [() -> Void] = []
    private var onClose: (() -> Void)?
    var isOpen: Bool { panel != nil }

    private let panelSize: CGFloat = 320
    private let radius: CGFloat = 80
    private let chip: CGFloat = 52
    private let iconSize: CGFloat = 48

    func show(entries: [RingEntry], center: CGPoint, screenFrame: CGRect,
              below window: NSWindow, onClose: @escaping () -> Void) {
        close()
        self.onClose = onClose
        actions = entries.map(\.action)

        let p = PetPanel(size: CGSize(width: panelSize, height: panelSize))
        p.setFrameOrigin(CGPoint(x: center.x - panelSize / 2, y: center.y - panelSize / 2))
        let content = NSView(frame: NSRect(x: 0, y: 0, width: panelSize, height: panelSize))
        p.contentView = content

        let n = entries.count
        let full = n > 5
        let upward = center.y < screenFrame.maxY - 160
        for (i, entry) in entries.enumerated() {
            let a: Double
            if full {
                a = Double.pi / 2 - 2 * Double.pi * Double(i) / Double(n)
            } else {
                let f = (Double(i) + 0.5) / Double(n)
                a = upward ? Double.pi - Double.pi * f : Double.pi + Double.pi * f
            }
            let cx = panelSize / 2 + radius * CGFloat(cos(a))
            let cy = panelSize / 2 + radius * CGFloat(sin(a))
            content.addSubview(makeChip(entry, index: i,
                                        frame: NSRect(x: cx - chip / 2, y: cy - chip / 2, width: chip, height: chip)))
        }

        p.alphaValue = 0
        p.order(.below, relativeTo: window.windowNumber)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            p.animator().alphaValue = 1
        }
        panel = p

        // 點到別的地方就收起來（滑鼠的全域監聽不需要輔助使用權限）
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.close()
        }
    }

    func close() {
        guard let p = panel else { return }
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
        p.orderOut(nil)
        panel = nil
        let cb = onClose
        onClose = nil
        cb?()
    }

    /// 只放圖示本身（App 圖示本來就是透明背景），加一點陰影讓它在任何桌布上都看得清楚。
    private func makeChip(_ entry: RingEntry, index: Int, frame: NSRect) -> NSView {
        let icon = entry.icon.copy() as! NSImage
        icon.size = NSSize(width: iconSize, height: iconSize)
        let b = RingButton(frame: frame)
        b.isBordered = false
        b.title = ""
        b.image = icon
        b.imagePosition = .imageOnly
        b.imageScaling = .scaleProportionallyUpOrDown
        b.toolTip = entry.title
        b.setAccessibilityLabel(entry.title)
        let shadow = NSShadow()
        shadow.shadowBlurRadius = 5
        shadow.shadowOffset = NSSize(width: 0, height: -2)
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
        b.wantsLayer = true
        b.shadow = shadow
        b.tag = index
        b.target = self
        b.action = #selector(tapped(_:))
        return b
    }

    @objc private func tapped(_ sender: NSButton) {
        guard actions.indices.contains(sender.tag) else { return }
        let act = actions[sender.tag]
        close()
        act()
    }
}
