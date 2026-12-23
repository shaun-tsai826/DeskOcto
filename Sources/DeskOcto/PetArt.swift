import CoreGraphics
import Foundation

enum EyeMode { case open, closed, wide }

/// 一個畫面的姿勢參數，由 PetController 依狀態算出來；每種寵物各自詮釋。
struct Pose {
    var squash = 1.0        // >1 壓扁，<1 拉長
    var legLen = 5          // 觸手長度（像素）
    var legPhase = 0.0
    var legAmp = 0.6        // 觸手擺動幅度
    var legSpread = 1.0     // >1 觸手張開，<0 往中間收攏（游泳推進時）
    var eyes: EyeMode = .open
    var look = 0            // -1 看左、0 正面、1 看右
    var wave = 0            // -1 舉左觸手、1 舉右觸手
    var wavePhase = 0.0
    var reach = false       // 「只露觸手」的探頭姿勢：觸手從頭頂往上伸
    var roll: Double? = nil // 縮成球滾動時的角度（弧度，順時針）；只有 rollsWhenMoving 的寵物會用到
    var exclaim = false
    var zzz = false
    var zzzPhase = 0.0
}

struct PixelFrame {
    static let size = 36    // 正方形，方便旋轉成貼牆、倒掛的樣子
    var pixels: [UInt8]
    var palette: [UInt32]
    var eyeRow = -1         // 眼睛最下面一列（露眼睛躲藏時對齊用）
    var bodyTop = -1        // 身體最上面一列（只露觸手時對齊用）

    func isOpaque(x: Int, y: Int) -> Bool {
        let s = Self.size
        guard x >= 0, y >= 0, x < s, y < s else { return false }
        return pixels[y * s + x] != 0
    }

    /// 順時針轉 90° × turns。
    func rotated(_ turns: Int) -> PixelFrame {
        let s = Self.size
        var f = self
        for _ in 0..<((turns % 4 + 4) % 4) {
            var out = [UInt8](repeating: 0, count: s * s)
            for y in 0..<s { for x in 0..<s { out[x * s + (s - 1 - y)] = f.pixels[y * s + x] } }
            f.pixels = out
        }
        return f
    }

    func makeImage() -> CGImage? {
        let s = Self.size
        var bytes = [UInt8](repeating: 0, count: s * s * 4)
        for i in 0..<(s * s) {
            let c = palette[Int(pixels[i])]
            let a = UInt32(c & 0xFF)
            bytes[i * 4 + 0] = UInt8(((c >> 24) & 0xFF) * a / 255)
            bytes[i * 4 + 1] = UInt8(((c >> 16) & 0xFF) * a / 255)
            bytes[i * 4 + 2] = UInt8(((c >> 8) & 0xFF) * a / 255)
            bytes[i * 4 + 3] = UInt8(a)
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: s, height: s, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: s * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false,
                       intent: .defaultIntent)
    }
}

/// 一種寵物：給牠一個調色盤和畫法就能加入選單。
/// 調色盤索引：0 透明、1 外框、2 身體、3 陰影、4 亮部、5 眼白、6 瞳孔、7 腮紅、8 特效、9 點綴
protocol Species {
    var id: String { get }
    var name: String { get }
    var palette: [UInt32] { get }
    /// 移動時是否縮成一顆球滾動（取代走路和游泳）。
    var rollsWhenMoving: Bool { get }
    func draw(_ p: Pose, into s: inout Sketch)
}

extension Species {
    var rollsWhenMoving: Bool { false }

    func render(_ p: Pose) -> PixelFrame {
        var s = Sketch()
        draw(p, into: &s)
        return s.finish(palette: palette)
    }
}

enum Pets {
    static let all: [Species] = [Octopus(), Jellyfish(), Slime(), Squid(), Cat(), Dog(), ChocolateFrog()]
    static func find(_ id: String) -> Species { all.first { $0.id == id } ?? all[0] }
}

/// 畫像素用的共用工具。
struct Sketch {
    static let S = PixelFrame.size
    static let outline: UInt8 = 1, body: UInt8 = 2, shade: UInt8 = 3, light: UInt8 = 4
    static let white: UInt8 = 5, pupil: UInt8 = 6, blush: UInt8 = 7, fx: UInt8 = 8, accent: UInt8 = 9

    var g = [UInt8](repeating: 0, count: S * S)
    let cx = Double(S) / 2

    mutating func put(_ x: Int, _ y: Int, _ c: UInt8) {
        guard x >= 1, y >= 1, x < Self.S - 1, y < Self.S - 1 else { return }   // 留 1px 給外框
        g[y * Self.S + x] = c
    }

    func get(_ x: Int, _ y: Int) -> UInt8 {
        guard x >= 0, y >= 0, x < Self.S, y < Self.S else { return 0 }
        return g[y * Self.S + x]
    }

    func isBody(_ x: Int, _ y: Int) -> Bool {
        let c = get(x, y)
        return c == Self.body || c == Self.shade || c == Self.light
    }

    /// 依在身體裡的相對位置決定用身體色、陰影或亮部。
    mutating func fillBody(_ x: Int, _ y: Int, dx: Double, dy: Double, shadeFrom: Double = 0.28) {
        var c = Self.body
        if dy > shadeFrom { c = Self.shade }
        if dx > -0.68, dx < -0.28, dy > -0.82, dy < -0.48 { c = Self.light }
        put(x, y, c)
    }

    /// 切掉下緣的橢圓。
    mutating func dome(cy: Double, rx: Double, ry: Double, bottom: Int, shadeFrom: Double = 0.28) {
        for y in 1...max(1, bottom) {
            for x in 1..<(Self.S - 1) {
                let dx = (Double(x) + 0.5 - cx) / rx
                let dy = (Double(y) + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1 { fillBody(x, y, dx: dx, dy: dy, shadeFrom: shadeFrom) }
            }
        }
    }

    /// 一排往下垂的觸手。
    mutating func legs(bases: [Int], top: Int, length: Int, pose p: Pose, skip: Int = -1,
                       color: UInt8 = body, tip: UInt8 = shade, phaseScale: Double = 1) {
        guard length > 0 else { return }
        for (i, base) in bases.enumerated() where i != skip {
            for k in 0..<length {
                let fk = Double(k)
                let off = sin(p.legPhase * phaseScale + Double(i) * 0.9 + fk * 0.7) * p.legAmp * (fk + 1) / Double(length)
                let splay = (Double(base) + 0.5 - cx) / 8 * fk * 0.3 * p.legSpread
                put(Int(floor(Double(base) + 0.5 + off + splay)), top + k, k == length - 1 ? tip : color)
            }
        }
    }

    /// 舉起來揮的一隻觸手。
    mutating func raisedArm(side: Int, x0: Double, y0: Double, length: Int = 7, phase: Double) {
        let s = Double(side)
        for k in 0..<length {
            let fk = Double(k)
            let x = Int(floor(x0 + s * fk * 0.9))
            let y = Int(floor(y0 - fk * 0.85 + sin(phase + fk * 0.8) * 0.9 * fk / Double(length - 1)))
            let c = k == length - 1 ? Self.shade : Self.body
            put(x, y, c)
            if k < length / 2 { put(x, y + 1, c) }
        }
    }

    /// 「只露觸手」：兩條觸手從身體往上伸、末端捲起來晃。
    mutating func reachArms(fromY: Int, length: Int, phase: Double, gap: Double = 3) {
        for j in [-1.0, 1.0] {
            var lastX = 0, lastY = 0
            for k in 0..<length {
                let fk = Double(k), f = fk / Double(length)
                let x = Int(floor(cx + j * gap + sin(phase + fk * 0.45 + j * 1.3) * 1.8 * f + j * fk * 0.1))
                let y = fromY - k
                put(x, y, k >= length - 2 ? Self.shade : Self.body)
                if f < 0.55 { put(j < 0 ? x - 1 : x + 1, y, Self.body) }
                lastX = x; lastY = y
            }
            let curl = sin(phase * 1.3 + j) > 0 ? 1 : -1
            put(lastX + curl, lastY, Self.shade)
            put(lastX + curl, lastY + 1, Self.shade)
        }
    }

    /// 眼睛、腮紅、嘴巴。lx 是左眼最左邊的像素，右眼自動對稱。
    mutating func face(lx: Int, ey: Int, pose p: Pose) {
        let rxp = Self.S - 2 - lx
        for (ex0, isLeft) in [(lx, true), (rxp, false)] {
            let ex = ex0 + p.look
            switch p.eyes {
            case .open:
                for dy in 0...1 { for dx in 0...1 { put(ex + dx, ey + dy, Self.pupil) } }
                put(ex, ey, Self.white)
            case .closed:
                put(ex, ey + 1, Self.pupil); put(ex + 1, ey + 1, Self.pupil)
            case .wide:
                for dy in -1...1 { for dx in 0...1 { put(ex + dx, ey + dy, Self.white) } }
                let px = p.look > 0 ? ex + 1 : (p.look < 0 ? ex : (isLeft ? ex + 1 : ex))
                put(px, ey, Self.pupil); put(px, ey + 1, Self.pupil)
            }
        }
        for x in [lx - 1, lx, rxp + 1, rxp + 2] {
            let bx = x + p.look
            if isBody(bx, ey + 2) { put(bx, ey + 2, Self.blush) }
        }
        if p.exclaim { put(Int(cx) - 1, ey + 2, Self.pupil); put(Int(cx), ey + 2, Self.pupil) }
    }

    /// 頭上的 z 和 !。
    mutating func effects(top: Int, rx: Double, pose p: Pose) {
        if p.zzz {
            let glyph = ["####", "..#.", ".#..", "####"]
            let rise = Int(fmod(p.zzzPhase * 2, 4))
            let bx = Int(cx + rx * 0.5), by = max(1, top - 5 - rise)
            for (dy, row) in glyph.enumerated() {
                for (dx, ch) in row.enumerated() where ch == "#" { put(bx + dx, by + dy, Self.fx) }
            }
        }
        if p.exclaim {
            let y0 = max(1, top - 7)
            for dy in [0, 1, 2, 4] { put(Int(cx) - 1, y0 + dy, Self.fx); put(Int(cx), y0 + dy, Self.fx) }
        }
    }

    /// 加外框，並記下眼睛和身體的位置。
    func finish(palette: [UInt32]) -> PixelFrame {
        let S = Self.S
        var out = g
        var eyeRow = -1, bodyTop = -1
        for y in 0..<S {
            for x in 0..<S {
                let c = g[y * S + x]
                if c == Self.white || c == Self.pupil { eyeRow = max(eyeRow, y) }
                if bodyTop < 0, c == Self.body || c == Self.shade || c == Self.light { bodyTop = y }
                if c == 0, get(x - 1, y) != 0 || get(x + 1, y) != 0 || get(x, y - 1) != 0 || get(x, y + 1) != 0 {
                    out[y * S + x] = Self.outline
                }
            }
        }
        return PixelFrame(pixels: out, palette: palette, eyeRow: eyeRow, bodyTop: bodyTop)
    }
}
