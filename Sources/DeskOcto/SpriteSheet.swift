import AppKit

/// 開發用：把每種寵物的代表姿勢排成一張放大的 PNG（一列一種寵物）。
enum SpriteSheet {
    private static func pose(_ f: (inout Pose) -> Void) -> Pose { var p = Pose(); f(&p); return p }

    static let poses: [(Pose, Int)] = [
        (Pose(), 0),                                                                         // 待機
        (pose { $0.squash = 1.07; $0.legPhase = 1.5; $0.legAmp = 1.3; $0.look = 1 }, 0),     // 走路
        (pose { $0.wave = 1; $0.wavePhase = 1 }, 0),                                         // 揮手
        (pose { $0.squash = 1.28; $0.legLen = 3; $0.legAmp = 0.25; $0.eyes = .closed; $0.zzz = true }, 0),
        (pose { $0.squash = 0.78; $0.legLen = 7; $0.legAmp = 0.9; $0.eyes = .wide }, 0),     // 被拖曳
        (pose { $0.squash = 0.86; $0.legLen = 6; $0.legPhase = 2; $0.legAmp = 1.5; $0.eyes = .wide; $0.exclaim = true }, 0),
        (pose { $0.squash = 0.75; $0.legLen = 8; $0.legSpread = -1.4; $0.legAmp = 0.3 }, 0), // 游泳：推進
        (pose { $0.squash = 1.1; $0.legLen = 5; $0.legSpread = 2.2; $0.legAmp = 0.3 }, 0),    // 游泳：張開
        (pose { $0.reach = true; $0.wavePhase = 1 }, 0),                                      // 只露觸手
        (pose { $0.reach = true; $0.wavePhase = 2 }, 1),                                      // 只露觸手（轉向）
        (pose { $0.look = 1 }, 2),                                                            // 倒掛露眼睛
        (pose { $0.roll = 0 }, 0),                                                            // 滾動
        (pose { $0.roll = 0.8 }, 0),
        (pose { $0.roll = 1.6 }, 0),
        (pose { $0.roll = 2.4 }, 0),
    ]

    static func export(to url: URL) {
        let s = 4, gap = 4, n = PixelFrame.size * s
        let cols = poses.count, rows = Pets.all.count
        let W = cols * (n + gap) + gap, H = rows * (n + gap) + gap
        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        ctx.setFillColor(CGColor(red: 0.55, green: 0.7, blue: 0.85, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        ctx.interpolationQuality = .none
        for (r, sp) in Pets.all.enumerated() {
            for (c, (p, turns)) in poses.enumerated() {
                guard let img = sp.render(p).rotated(turns).makeImage() else { continue }
                let y = H - (r + 1) * (n + gap)
                ctx.draw(img, in: CGRect(x: gap + c * (n + gap), y: y, width: n, height: n))
            }
        }
        guard let out = ctx.makeImage() else { return }
        try? NSBitmapImageRep(cgImage: out).representation(using: .png, properties: [:])?.write(to: url)
    }
}
