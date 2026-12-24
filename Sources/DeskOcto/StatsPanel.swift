import AppKit
import SwiftUI

/// 點選單列圖示後出現的系統資訊面板。
final class StatsPanel: NSObject, NSPopoverDelegate {
    private let popover = NSPopover()
    private let model = StatsPanelModel()

    /// 按下漢堡按鈕。
    var onMenu: (() -> Void)? {
        get { model.onMenu }
        set { model.onMenu = newValue }
    }
    /// 面板打開或關閉時通知，讓取樣器知道要不要讀全部資訊。
    var onVisibilityChange: ((Bool) -> Void)?

    override init() {
        super.init()
        popover.behavior = .transient   // 點面板以外的地方就關閉
        popover.delegate = self
        let host = NSHostingController(rootView: StatsPanelView(model: model))
        host.sizingOptions = .preferredContentSize   // 內容行數改變時，面板跟著調整高度
        popover.contentViewController = host
    }

    var isShown: Bool { popover.isShown }

    func show(from view: NSView) {
        onVisibilityChange?(true)       // 先讀好數字再打開，不會閃過空白
        popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    /// 換寵物時，標題列的圖和面板顏色一起換。
    func setPet(_ image: NSImage, accent: PanelAccent) {
        model.pet = image
        model.accent = Color(nsColor: accent.nsColor)
    }

    func close() { popover.performClose(nil) }

    func update(_ snapshot: SystemSnapshot) {
        let sections = StatSection.all(from: snapshot)
        if sections != model.sections { model.sections = sections }
    }

    func popoverDidClose(_ notification: Notification) { onVisibilityChange?(false) }
}

final class StatsPanelModel: ObservableObject {
    @Published var sections = StatSection.all(from: SystemSnapshot())
    @Published var pet: NSImage?
    @Published var accent = Color.accentColor
    var onMenu: (() -> Void)?
}

/// 面板的固定用色。淺色、深色各一組，跟著系統切換；強調色跟著寵物，見 PanelAccent。
private enum PanelColor {
    static let secondary = dynamic(light: 0x5A5A60, dark: 0xB0B0B8)
    static let track = Color.primary.opacity(0.13)

    private static func dynamic(light: Int, dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { look in
            let v = look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255,
                           blue: CGFloat(v & 255) / 255, alpha: 1)
        })
    }
}

struct StatsPanelView: View {
    static let width: CGFloat = 290
    @ObservedObject var model: StatsPanelModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.bottom, 8)
            ForEach(Array(model.sections.enumerated()), id: \.offset) { _, s in
                DottedLine()
                SectionView(section: s, accent: model.accent).padding(.vertical, 8)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .frame(width: Self.width)
    }

    private var header: some View {
        HStack(spacing: 8) {
            if let pet = model.pet {
                Image(nsImage: pet).interpolation(.none).accessibilityHidden(true)
            }
            Text(Strings.statsTitle).font(.system(size: 13, weight: .semibold))
            Spacer()
            Button { model.onMenu?() } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 28, height: 26)
                    .background(RoundedRectangle(cornerRadius: 6).fill(PanelColor.track))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Strings.statsMenuButton)
            .accessibilityLabel(Strings.statsMenuButton)
        }
    }
}

private struct SectionView: View {
    let section: StatSection
    let accent: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            PixelIconView(icon: section.icon).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                line(section.title, section.value).font(.system(size: 13, weight: .semibold).monospacedDigit())
                ForEach(section.rows, id: \.label) { r in
                    line(r.label, r.value, labelColor: PanelColor.secondary).font(.system(size: 12).monospacedDigit())
                }
                switch section.graphic {
                case .none: EmptyView()
                case .bar(let v): PixelBar(percent: v, accent: accent).padding(.top, 4)
                case .history(let v): PixelHistory(values: v, accent: accent).padding(.top, 4)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func line(_ label: String, _ value: String, labelColor: Color = .primary) -> some View {
        HStack(spacing: 6) {
            Text(label).foregroundColor(labelColor).layoutPriority(1)
            Spacer(minLength: 0)
            Text(value).truncationMode(.middle)   // 很長的 IPv6 位址省略中間，不換行
        }
        .lineLimit(1)
    }
}

private struct PixelIconView: View {
    let icon: PixelIcon
    private let cell: CGFloat = 2

    var body: some View {
        Canvas { ctx, _ in
            for (y, row) in icon.rows.enumerated() {
                for (x, c) in row.enumerated() where c == "#" {
                    ctx.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)), with: .color(.primary))
                }
            }
        }
        .frame(width: 12 * cell, height: 12 * cell)
        .accessibilityHidden(true)
    }
}

/// 20 格的長條，每格 5%。
struct PixelBar: View {
    static let cells = 20
    static func litCells(_ percent: Double) -> Int { min(cells, max(0, Int((percent / 100 * Double(cells)).rounded()))) }
    let percent: Double
    let accent: Color

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<Self.cells, id: \.self) { i in
                Rectangle().fill(i < Self.litCells(percent) ? accent : PanelColor.track)
            }
        }
        .frame(height: 9)
        .accessibilityHidden(true)
    }
}

/// 最近 2 分鐘的使用率，最新的在最右邊；一直條是一次取樣，一格是 12.5%。
private struct PixelHistory: View {
    let values: [Double]
    let accent: Color
    private let levels = 8

    var body: some View {
        Canvas { ctx, size in
            let pitch = size.width / CGFloat(UsageHistory.capacity)
            let snap = { (v: CGFloat) in (v * 2).rounded() / 2 }   // 對齊半點，Retina 螢幕上邊緣才銳利
            for (i, v) in values.enumerated() {
                let slot = CGFloat(UsageHistory.capacity - values.count + i)
                let x = snap(slot * pitch), right = snap((slot + 1) * pitch) - 1
                let lit = min(levels, max(1, Int((v / 100 * Double(levels)).rounded(.up))))
                for k in 0..<lit {
                    ctx.fill(Path(CGRect(x: x, y: size.height - CGFloat(k) * 3 - 2, width: right - x, height: 2)),
                             with: .color(accent))
                }
            }
        }
        .frame(height: CGFloat(levels) * 3)
        .accessibilityHidden(true)
    }
}

private struct DottedLine: View {
    var body: some View {
        Canvas { ctx, size in
            for x in stride(from: CGFloat(0), to: size.width, by: 4) {
                ctx.fill(Path(CGRect(x: x, y: 0, width: 2, height: 2)), with: .color(PanelColor.track))
            }
        }
        .frame(height: 2)
        .accessibilityHidden(true)
    }
}
