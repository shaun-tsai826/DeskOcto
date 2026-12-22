import AppKit

// 畫 App icon：章魚躲在視窗後面探頭。用和寵物相同的調色盤與畫法，由 scripts/make-icon.sh 執行。
// 用法：make-icon <輸出的 .iconset 資料夾>

typealias Grid = [UInt32]
let N = PixelFrame.size
let canvas = 1024.0, cell = 26.0
let origin = (canvas - Double(N) * cell) / 2
let palette = Octopus().palette

func color(_ h: UInt32) -> CGColor {
    CGColor(srgbRed: Double(h >> 24 & 255) / 255, green: Double(h >> 16 & 255) / 255,
            blue: Double(h >> 8 & 255) / 255, alpha: Double(h & 255) / 255)
}

func makeContext(_ size: Int) -> CGContext {
    CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
              space: CGColorSpace(name: CGColorSpace.sRGB)!,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func rect(_ g: inout Grid, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32) {
    for j in y..<(y + h) { for i in x..<(x + w) where i >= 0 && j >= 0 && i < N && j < N { g[j * N + i] = c } }
}

/// 把 Sketch 畫好的東西加上外框，貼到底圖上。
func stamp(_ s: Sketch, onto g: inout Grid) {
    let f = s.finish(palette: palette)
    for i in 0..<(N * N) where f.pixels[i] != 0 { g[i] = palette[Int(f.pixels[i])] }
}

func drawIcon() -> Grid {
    var g = Grid(repeating: 0, count: N * N)
    // 夜空
    let sky: [UInt32] = [0x4B4391FF, 0x574DA3FF, 0x655AB5FF, 0x7568C6FF]
    for y in 0..<N { rect(&g, 0, y, N, 1, sky[y * sky.count / N]) }
    for (x, y) in [(7, 7), (28, 8), (30, 15), (5, 14)] { rect(&g, x, y, 1, 1, 0xFFE066FF) }
    // 頭和臉
    var head = Sketch()
    head.dome(cy: 18, rx: 11.5, ry: 11, bottom: 26, shadeFrom: 0.6)
    stamp(head, onto: &g)
    for x in [11, 22] {
        rect(&g, x, 15, 3, 4, palette[Int(Sketch.pupil)])
        rect(&g, x, 15, 1, 1, palette[Int(Sketch.white)])
    }
    for x in [9, 24] { rect(&g, x, 19, 3, 1, palette[Int(Sketch.blush)]) }
    // 視窗
    rect(&g, 0, 21, N, 1, palette[Int(Sketch.outline)])
    rect(&g, 0, 22, N, 4, 0xF3ECFFFF)
    rect(&g, 0, 26, N, 1, 0xCFC3E8FF)
    rect(&g, 0, 27, N, 9, 0xFFFFFFFF)
    for (i, c) in [UInt32(0xFF6B6BFF), 0xFFD166FF, 0x5FD38DFF].enumerated() { rect(&g, 14 + i * 3, 23, 2, 2, c) }
    // 搭在標題列上的觸手
    var arms = Sketch()
    for x in [7, 25] {
        for y in 20...25 {
            for w in 0..<4 where !(y == 25 && (w == 0 || w == 3)) {
                arms.put(x + w, y, y >= 24 ? Sketch.shade : Sketch.body)
            }
        }
    }
    stamp(arms, onto: &g)
    return g
}

/// 放大成 1024×1024，並裁成 macOS 的圓角方形（四周各留 100）。
func render(_ g: Grid) -> CGImage {
    let c = makeContext(Int(canvas))
    c.addPath(CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                     cornerWidth: 185, cornerHeight: 185, transform: nil))
    c.clip()
    c.setShouldAntialias(false)
    for y in 0..<N {
        for x in 0..<N {
            c.setFillColor(color(g[y * N + x]))
            c.fill(CGRect(x: origin + Double(x) * cell, y: canvas - origin - Double(y + 1) * cell, width: cell, height: cell))
        }
    }
    return c.makeImage()!
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let master = render(drawIcon())
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = points * scale
        let c = makeContext(px)
        c.interpolationQuality = .high
        c.draw(master, in: CGRect(x: 0, y: 0, width: px, height: px))
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        let png = NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
        try png.write(to: folder.appendingPathComponent(name))
    }
}
