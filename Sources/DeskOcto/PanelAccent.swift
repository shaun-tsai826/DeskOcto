import AppKit

struct RGB: Hashable {
    var r: Double, g: Double, b: Double   // 0～1

    init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
    /// 例如 0xC9405C。
    init(_ hex: UInt32) {
        self.init(r: Double(hex >> 16 & 255) / 255, g: Double(hex >> 8 & 255) / 255, b: Double(hex & 255) / 255)
    }
    /// 寵物調色盤的格式，最後兩位是透明度，這裡不使用。
    init(rgba: UInt32) { self.init(rgba >> 8) }

    var nsColor: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }

    /// 往白色（1）或黑色（0）靠近一點。
    func mixed(toward v: Double, by k: Double) -> RGB {
        RGB(r: r + (v - r) * k, g: g + (v - g) * k, b: b + (v - b) * k)
    }

    /// 人眼感受到的亮度（WCAG 的算法）。
    var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    /// 對比，1（相同）到 21（黑白）。圖形要看得清楚，至少要 3。
    func contrast(with o: RGB) -> Double {
        (max(luminance, o.luminance) + 0.05) / (min(luminance, o.luminance) + 0.05)
    }
}

/// 面板長條和小圖的顏色，取自目前寵物的調色盤；不夠清楚時自動調深或調亮，所以新增寵物時不必另外設定。
struct PanelAccent: Hashable {
    static let lightBackground = RGB(0xF4F4F6), darkBackground = RGB(0x2B2B30)
    private static let minContrast = 3.0

    let light: RGB, dark: RGB

    init(palette: [UInt32]) {
        let body = RGB(rgba: palette[Int(Sketch.body)]), shade = RGB(rgba: palette[Int(Sketch.shade)])
        light = Self.adjust(shade, against: Self.lightBackground, toward: 0)
        // 身體接近白色時（小魷魚）改用陰影色，才看得出是哪種寵物
        dark = Self.adjust(body.luminance > 0.8 ? shade : body, against: Self.darkBackground, toward: 1)
    }

    private static func adjust(_ c: RGB, against background: RGB, toward v: Double) -> RGB {
        var c = c
        for _ in 0..<100 where c.contrast(with: background) < minContrast { c = c.mixed(toward: v, by: 0.05) }
        return c
    }

    var nsColor: NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark.nsColor : light.nsColor }
    }
}
