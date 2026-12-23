import Foundation

private let S = Sketch.S

struct Octopus: Species {
    let id = "octopus"
    let name = Strings.petOctopus
    let palette: [UInt32] = [
        0x00000000, 0x3B1F2EFF, 0xF07A8AFF, 0xC85570FF, 0xFFC4CDFF,
        0xFFFFFFFF, 0x231A33FF, 0xFFA3B4FF, 0xFFE066FF, 0xFFA3B4FF,
    ]

    func draw(_ p: Pose, into s: inout Sketch) {
        let rx = 9 * p.squash, ry = 7 / p.squash
        let bottom = S - 2 - p.legLen
        let cy = Double(bottom) + 0.5 - ry * 0.45
        s.dome(cy: cy, rx: rx, ry: ry, bottom: bottom)
        let raised = p.wave > 0 ? 7 : (p.wave < 0 ? 0 : -1)
        s.legs(bases: [10, 12, 14, 16, 19, 21, 23, 25], top: bottom + 1, length: p.legLen, pose: p, skip: raised)
        if p.wave != 0 {
            s.raisedArm(side: p.wave, x0: s.cx + Double(p.wave) * rx * 0.85, y0: Double(bottom) - 1, phase: p.wavePhase)
        }
        if p.reach { s.reachArms(fromY: Int(cy), length: 17, phase: p.wavePhase) }
        s.face(lx: Int(floor(s.cx - rx * 0.36)) - 1, ey: Int(floor(cy - ry * 0.1)), pose: p)
        s.effects(top: Int(floor(cy - ry)), rx: rx, pose: p)
    }
}

struct Jellyfish: Species {
    let id = "jellyfish"
    let name = Strings.petJellyfish
    let palette: [UInt32] = [
        0x00000000, 0x2B2A55FF, 0x9AD9FFE6, 0x63AEEBE6, 0xE4F7FFF0,
        0xFFFFFFFF, 0x1E2140FF, 0xFFB3D1FF, 0xFFE066FF, 0xC9A8FFFF,
    ]

    func draw(_ p: Pose, into s: inout Sketch) {
        let L = p.legLen + 3                 // 水母觸手比較長
        let rx = 8.5 * p.squash, ry = 6.5 / p.squash
        let bottom = S - 2 - L
        let cy = Double(bottom) + 0.5 - ry * 0.15
        s.dome(cy: cy, rx: rx, ry: ry, bottom: bottom, shadeFrom: 0.05)
        // 傘緣的荷葉邊
        for x in 1..<(S - 1) where x % 2 == 0 && s.isBody(x, bottom) { s.put(x, bottom + 1, Sketch.shade) }
        // 傘裡的四葉花紋
        let ix = Int(s.cx), iy = Int(cy - ry * 0.55)
        for (dx, dy) in [(-2, 0), (1, 0), (-1, -1), (0, -1)] where s.isBody(ix + dx, iy + dy) {
            s.put(ix + dx, iy + dy, Sketch.accent)
        }
        let raised = p.wave > 0 ? 5 : (p.wave < 0 ? 0 : -1)
        s.legs(bases: [10, 13, 16, 19, 22, 25], top: bottom + 1, length: L, pose: p, skip: raised,
               color: Sketch.shade, tip: Sketch.shade)
        s.legs(bases: [17, 18], top: bottom + 1, length: max(1, L - 3), pose: p,
               color: Sketch.accent, tip: Sketch.accent, phaseScale: 0.7)
        if p.wave != 0 {
            s.raisedArm(side: p.wave, x0: s.cx + Double(p.wave) * rx * 0.85, y0: Double(bottom) - 1, phase: p.wavePhase)
        }
        if p.reach { s.reachArms(fromY: Int(cy), length: 16, phase: p.wavePhase) }
        s.face(lx: Int(floor(s.cx - rx * 0.36)) - 1, ey: Int(floor(cy - ry * 0.35)), pose: p)
        s.effects(top: Int(floor(cy - ry)), rx: rx, pose: p)
    }
}

struct Slime: Species {
    let id = "slime"
    let name = Strings.petSlime
    let palette: [UInt32] = [
        0x00000000, 0x1F3B2AFF, 0x7BDC8AFF, 0x4FB067FF, 0xD8FFE0FF,
        0xFFFFFFFF, 0x1A2A22FF, 0xFFA8B8FF, 0xFFE066FF, 0xB5F0C0FF,
    ]

    func draw(_ p: Pose, into s: inout Sketch) {
        // 走路時一跳一跳；被拖著時往下滴
        let hop = p.legAmp > 1 ? max(0, sin(p.legPhase)) * 2.5 : 0
        let drip = p.legLen >= 6 ? 3 : 0
        let rx = 9.5 * p.squash, ry = 8 / p.squash
        let bottom = S - 2 - drip - Int(hop.rounded())
        let cy = Double(bottom) + 0.5 - ry * 0.45
        for y in 1...bottom {
            for x in 1..<(S - 1) {
                let dx = (Double(x) + 0.5 - s.cx) / rx
                let dy = (Double(y) + 0.5 - cy) / ry
                guard dy >= -1 else { continue }
                let half = dy < 0 ? sqrt(max(0, 1 - dy * dy)) : 1 - 0.25 * pow(dy / 0.45, 3)
                if abs(dx) <= half { s.fillBody(x, y, dx: dx, dy: dy, shadeFrom: 0.2) }
            }
        }
        if drip > 0 {
            for k in 1...drip { s.put(Int(s.cx) - 1, bottom + k, Sketch.shade) }
            s.put(Int(s.cx), bottom + 1, Sketch.shade)
        }
        // 身體裡的小氣泡
        let bx = Int(s.cx + rx * 0.45), by = Int(cy + ry * 0.05)
        if s.isBody(bx, by) { s.put(bx, by, Sketch.accent) }
        if s.isBody(bx - 1, by + 2) { s.put(bx - 1, by + 2, Sketch.accent) }
        if p.wave != 0 {
            s.raisedArm(side: p.wave, x0: s.cx + Double(p.wave) * rx * 0.8, y0: Double(bottom) - 2, length: 5, phase: p.wavePhase)
        }
        if p.reach {   // 從頭頂冒出一坨黏液
            let top = Int(cy - ry)
            var x = Int(s.cx) - 1
            for k in 0..<10 {
                x = Int(floor(s.cx - 1 + sin(p.wavePhase + Double(k) * 0.5) * 1.4 * Double(k) / 9))
                s.put(x, top - k, Sketch.body); s.put(x + 1, top - k, Sketch.body)
            }
            for dy in -2...0 { for dx in -1...2 { s.put(x + dx, top - 9 + dy, Sketch.body) } }
            s.put(x, top - 11, Sketch.light)
        }
        s.face(lx: Int(floor(s.cx - rx * 0.33)) - 1, ey: Int(floor(cy - ry * 0.15)), pose: p)
        s.effects(top: Int(floor(cy - ry)), rx: rx, pose: p)
    }
}

struct Squid: Species {
    let id = "squid"
    let name = Strings.petSquid
    let palette: [UInt32] = [
        0x00000000, 0x2E2244FF, 0xF3E6FFFF, 0xCDB4E8FF, 0xFFFFFFFF,
        0xFFFFFFFF, 0x2E2244FF, 0xFFB3C8FF, 0xFFE066FF, 0xFF8FB0FF,
    ]

    func draw(_ p: Pose, into s: inout Sketch) {
        let L = p.legLen
        let rx = 6 * p.squash, ry = 9.5 / p.squash
        let bottom = S - 2 - L - 2
        let cy = Double(bottom) + 0.5 - ry * 0.3
        // 尖頭的身體
        for y in 1...bottom {
            for x in 1..<(S - 1) {
                let dx = (Double(x) + 0.5 - s.cx) / rx
                let dy = (Double(y) + 0.5 - cy) / ry
                var half = sqrt(max(0, 1 - dy * dy))
                if dy < -0.2 { half *= 1 + (dy + 0.2) * 0.55 }
                if abs(dx) <= half { s.fillBody(x, y, dx: dx, dy: dy, shadeFrom: 0.15) }
            }
        }
        // 頭頂兩側的三角鰭
        for y in 1...bottom {
            let dy = (Double(y) + 0.5 - cy) / ry
            guard dy > -0.95, dy < -0.35 else { continue }
            let w = Int((3.2 * (1 - abs(dy + 0.65) / 0.3)).rounded())
            guard w > 0, let minX = (1..<(S - 1)).first(where: { s.isBody($0, y) }),
                  let maxX = (1..<(S - 1)).last(where: { s.isBody($0, y) }) else { continue }
            for i in 1...w { s.put(minX - i, y, Sketch.shade); s.put(maxX + i, y, Sketch.shade) }
        }
        // 斑點
        for (fx, fy) in [(-2.0, -0.3), (2.0, -0.1), (0.0, -0.55)] {
            let x = Int(s.cx + fx), y = Int(cy + ry * fy)
            if s.isBody(x, y) { s.put(x, y, Sketch.accent) }
        }
        let raised = p.wave > 0 ? 5 : (p.wave < 0 ? 0 : -1)
        s.legs(bases: [12, 14, 16, 19, 21, 23], top: bottom + 1, length: L, pose: p, skip: raised)
        s.legs(bases: [17, 18], top: bottom + 1, length: L + 2, pose: p, phaseScale: 0.6)   // 兩條長觸腕
        if p.wave != 0 {
            s.raisedArm(side: p.wave, x0: s.cx + Double(p.wave) * rx * 0.9, y0: Double(bottom), phase: p.wavePhase)
        }
        if p.reach { s.reachArms(fromY: Int(cy), length: 18, phase: p.wavePhase) }
        s.face(lx: Int(floor(s.cx - rx * 0.45)) - 1, ey: bottom - 3, pose: p)
        s.effects(top: Int(floor(cy - ry)), rx: rx, pose: p)
    }
}

// MARK: - 陸地動物（正面坐姿）

/// 貓和狗共用的骨架：坐著的身體、圓頭、兩隻前腳、後腳、尾巴。
private struct Furry {
    let p: Pose
    let paw: Int, bottom: Int
    let brx: Double, bry: Double, bcy: Double
    let hrx: Double, hry: Double, hcy: Double
    var headTop: Int { Int(floor(hcy - hry)) }
    var ey: Int { Int(floor(hcy + hry * 0.05)) - 1 }
    var lx: Int { Int(floor(18 - hrx * 0.4)) - 1 }

    init(_ p: Pose) {
        self.p = p
        paw = max(1, p.legLen - 3)
        bottom = S - 2 - paw
        brx = 7 * p.squash; bry = 4.5 / p.squash
        bcy = Double(bottom) + 0.5 - bry * 0.55
        hrx = 7.5 * p.squash; hry = 5.8 / p.squash
        hcy = bcy - bry * 0.8 - hry * 0.55
    }

    func bodyAndHead(_ s: inout Sketch) {
        for y in 1...bottom {
            for x in 1..<(S - 1) {
                let dx = (Double(x) + 0.5 - s.cx) / brx, dy = (Double(y) + 0.5 - bcy) / bry
                if dx * dx + dy * dy <= 1 { s.put(x, y, dy > 0.7 ? Sketch.shade : Sketch.body) }
            }
        }
        for y in 1...bottom {
            for x in 1..<(S - 1) {
                let dx = (Double(x) + 0.5 - s.cx) / hrx, dy = (Double(y) + 0.5 - hcy) / hry
                if dx * dx + dy * dy <= 1 { s.fillBody(x, y, dx: dx, dy: dy, shadeFrom: 2) }
            }
        }
    }

    /// 前腳兩隻（走路時輪流抬起），後腳露一點點。
    /// 尾巴在右邊，所以揮手一律舉左手。
    var waveSide: Int { p.wave != 0 ? -1 : 0 }

    func paws(_ s: inout Sketch) {
        let spread = Int(((p.legSpread - 1) * 1.5).rounded())
        let lift = p.legAmp > 1 ? sin(p.legPhase) : 0
        for (side, x0) in [(-1, 13 - spread), (1, 21 + spread)] where side != waveSide {
            let len = paw - ((side < 0 ? lift > 0.3 : lift < -0.3) ? 1 : 0)
            guard len > 0 else { continue }
            for k in 1...len {
                let c = k == len ? Sketch.light : Sketch.body
                s.put(x0, bottom + k, c); s.put(x0 + 1, bottom + k, c)
            }
        }
        for x in [10, 11, 24, 25] where paw > 1 { s.put(x, bottom + 1, Sketch.shade) }
    }

    func raisedPaw(_ s: inout Sketch) {
        guard waveSide != 0 else { return }
        s.raisedArm(side: waveSide, x0: s.cx + Double(waveSide) * brx * 0.95, y0: bcy - 1, length: 6, phase: p.wavePhase)
    }

    /// 只露手：兩隻手掌從頭頂往上伸。
    /// 只露手：兩隻粗短的手掌從頭頂伸出來，掌心有粉紅肉球，左右輪流伸縮像在撥東西。
    /// peekTop 是躲藏時被藏起來的最上面一列（貓是耳尖、狗是頭頂），手掌要伸過這一列。
    func reachPaws(_ s: inout Sketch, peekTop: Int) {
        guard p.reach else { return }
        for j in [-1, 1] {
            let pat = sin(p.wavePhase * 1.5 + (j > 0 ? Double.pi : 0))
            let top = peekTop - 6 - Int((pat * 1.5).rounded())
            let x0 = 18 + j * 3 - 1 + (pat > 0.6 ? j : 0)
            for y in (top + 3)...Int(bcy) { for dx in 0...2 { s.put(x0 + dx, y, Sketch.body) } }
            // 手掌比手臂寬一格，往外側長；掌心是粉紅肉球
            let px = j < 0 ? x0 - 1 : x0
            let rows: [[UInt8]] = [
                [Sketch.body, Sketch.body, Sketch.body, Sketch.body],
                [Sketch.accent, Sketch.body, Sketch.body, Sketch.accent],
                [Sketch.light, Sketch.accent, Sketch.accent, Sketch.light],
            ]
            for (dy, row) in rows.enumerated() { for (dx, c) in row.enumerated() { s.put(px + dx, top + dy, c) } }
        }
    }
}

struct Cat: Species {
    let id = "cat"
    let name = Strings.petCat
    let rollsWhenMoving = true
    let palette: [UInt32] = [
        0x00000000, 0x3A2418FF, 0xF6A85CFF, 0xDB823CFF, 0xFFD8A8FF,
        0xFFFFFFFF, 0x2A1A12FF, 0xFF9FA8FF, 0xFFE066FF, 0xFF8FA3FF,
    ]

    func draw(_ p: Pose, into s: inout Sketch) {
        if let a = p.roll { drawBall(a, into: &s); return }
        let f = Furry(p)
        // 往上翹、會慢慢擺的長尾巴
        for k in 0..<9 {
            let fk = Double(k)
            let x = Int(floor(s.cx + f.brx * 0.75 + fk * 0.6 + sin(p.legPhase * 0.4 + fk * 0.5) * fk * 0.18))
            let y = Int(floor(f.bcy + 1 - fk * 1.0))
            s.put(x, y, k > 6 ? Sketch.shade : Sketch.body); s.put(x + 1, y, Sketch.body)
        }
        f.bodyAndHead(&s)
        // 尖耳朵（內側粉紅）
        let base = Int(floor(f.hcy - f.hry * 0.7))
        let ex = Int(floor(s.cx - f.hrx * 0.55))
        for r in 0..<4 {
            for dx in 0...r {
                let x = ex - r / 2 + dx, y = base - 3 + r
                let c: UInt8 = (r >= 2 && dx > 0 && dx < r) ? Sketch.accent : Sketch.body
                s.put(x, y, c); s.put(S - 1 - x, y, c)
            }
        }
        // 額頭的虎斑
        let t = f.headTop + 1
        for (x, y) in [(17, t), (18, t), (17, t + 1), (18, t + 1), (14, t + 2), (21, t + 2)] where s.isBody(x, y) {
            s.put(x, y, Sketch.shade)
        }
        f.paws(&s)
        f.raisedPaw(&s)
        f.reachPaws(&s, peekTop: f.headTop - 3)
        s.face(lx: f.lx, ey: f.ey, pose: p)
        if !p.exclaim { s.put(17, f.ey + 2, Sketch.accent); s.put(18, f.ey + 2, Sketch.accent) }   // 鼻子
        s.effects(top: f.headTop - 3, rx: f.hrx, pose: p)
    }
}

struct Dog: Species {
    let id = "dog"
    let name = Strings.petDog
    let rollsWhenMoving = true
    let palette: [UInt32] = [
        0x00000000, 0x3A2A1EFF, 0xE9C28EFF, 0xC79A62FF, 0xFFF3DFFF,
        0xFFFFFFFF, 0x2A1E16FF, 0xFF8E9EFF, 0xFFE066FF, 0x8B5A3CFF,
    ]

    func draw(_ p: Pose, into s: inout Sketch) {
        if let a = p.roll { drawBall(a, into: &s); return }
        let f = Furry(p)
        // 捲起來的短尾巴，開心時（走路、揮手）搖得快
        let wag = Int((sin(p.legPhase * 1.5 + p.wavePhase * 2) * 1.2).rounded())
        let tx = Int(floor(s.cx + f.brx * 0.7)), ty = Int(floor(f.bcy))
        for (dx, dy) in [(0, 0), (1, -1), (2, -2), (2, -3), (1, -4), (0, -4)] {
            s.put(tx + dx + (dy < -1 ? wag : 0), ty + dy, Sketch.body)
            s.put(tx + dx + 1 + (dy < -1 ? wag : 0), ty + dy, Sketch.body)
        }
        f.bodyAndHead(&s)
        // 口鼻的白色區塊
        let ey = f.ey
        for y in (ey + 1)...(ey + 4) {
            for x in 13...22 {
                let dx = (Double(x) + 0.5 - s.cx) / 3.4, dy = (Double(y) + 0.5 - (Double(ey) + 2.8)) / 2
                if dx * dx + dy * dy <= 1, s.isBody(x, y) { s.put(x, y, Sketch.light) }
            }
        }
        // 垂下來的耳朵
        let top = f.headTop
        let earX = Int(floor(s.cx - f.hrx)) - 1
        for k in 0..<7 {
            let w = k < 5 ? 3 : 2
            for dx in 0..<w {
                let x = earX + dx + (k > 3 ? 1 : 0)
                s.put(x, top + 1 + k, Sketch.accent); s.put(S - 1 - x, top + 1 + k, Sketch.accent)
            }
        }
        f.paws(&s)
        f.raisedPaw(&s)
        f.reachPaws(&s, peekTop: f.headTop)
        s.face(lx: f.lx, ey: ey, pose: p)
        if !p.exclaim {
            s.put(17, ey + 2, Sketch.pupil); s.put(18, ey + 2, Sketch.pupil)          // 鼻子
            if p.legAmp > 1 || p.wave != 0 { s.put(17, ey + 4, Sketch.blush) }       // 吐舌頭
        }
        s.effects(top: top, rx: f.hrx, pose: p)
    }
}

/// 巧克力蛙：大頭小身體，黑糖珍珠般的大眼睛凸在頭頂，指頭圓圓的；走路時一跳一跳。
struct ChocolateFrog: Species {
    let id = "frog"
    let name = Strings.petFrog
    let palette: [UInt32] = [
        0x00000000, 0x33180EFF, 0x9C6040FF, 0x74432BFF, 0xE3B48FFF,
        0xFFFFFFFF, 0x1A0E10FF, 0xF2958CFF, 0xFFE066FF, 0xD6A27CFF,
    ]

    func draw(_ p: Pose, into s: inout Sketch) {
        let jump = p.legAmp > 1 ? max(0, sin(p.legPhase)) : 0
        let hop = Int((jump * 4).rounded())
        let leg = max(1, p.legLen - 3)
        let bottom = S - 2 - leg - hop
        let feet = bottom + leg + min(hop, 2)          // 跳起來時腳往下伸
        let hrx = 10 * p.squash, hry = 5.2 / p.squash
        let brx = 7.5 * p.squash, bry = 5 / p.squash
        let hcy = Double(bottom) + 0.5 - 6 / p.squash
        let ex = Int((hrx * 0.58).rounded()), ey = Int(floor(hcy - hry * 0.9))
        let headTop = ey - 3

        // 折在兩側的後腿
        let hx = Int((brx * 1.05).rounded())
        for side in [-1, 1] {
            for y in (bottom - 4)...bottom {
                let half = [1, 2, 3, 3, 2][y - bottom + 4]
                for dx in -half...half { s.put(mirror(hx + dx, side), y, y >= bottom - 1 ? Sketch.shade : Sketch.body) }
            }
            for y in bottom...feet { s.put(mirror(hx + 1, side), y, Sketch.shade) }
            for dx in 1...3 { s.put(mirror(hx + dx, side), feet, Sketch.light) }
        }

        // 小小的身體
        ellipse(&s, cy: Double(bottom) + 0.5 - bry * 0.6, rx: brx, ry: bry, bottom: bottom, color: Sketch.body)

        // 前腳
        for side in [-1, 1] where side != p.wave {
            for y in (bottom - 2)...feet { s.put(mirror(3, side), y, Sketch.body); s.put(mirror(4, side), y, Sketch.body) }
            for dx in 2...5 { s.put(mirror(dx, side), feet, Sketch.light) }
        }
        if p.reach {
            for side in [-1, 1] {
                let pat = Int((sin(p.wavePhase * 1.5 + (side > 0 ? .pi : 0)) * 1.5).rounded())
                hand(&s, x: 3, y: headTop - 5 + pat, side: side, armTo: Int(hcy))
            }
        }

        // 圓圓扁扁的大頭，眼睛凸在頭頂兩側；先在下緣墊一圈陰影，頭和身體才分得開
        ellipse(&s, cy: hcy + 1, rx: hrx, ry: hry, bottom: bottom, color: Sketch.shade)
        ellipse(&s, cy: hcy, rx: hrx, ry: hry, bottom: bottom, color: Sketch.body)
        for side in [-1, 1] { disc(&s, x: mirror(ex, side), y: ey, r: 3, color: Sketch.body) }
        if p.wave != 0 {
            let sway = sin(p.wavePhase) > 0 ? 1 : 0
            let x = Int(hrx) + 1 + sway, elbow = Int(hcy) + 4
            hand(&s, x: x, y: Int(hcy) - 1, side: p.wave, armTo: elbow)
            for dx in hx...(x + 1) { for dy in 0...1 { s.put(mirror(dx, p.wave), elbow + dy, Sketch.body) } }   // 接到肩膀
        }
        face(&s, p, ex: ex, ey: ey, hcy: hcy, hry: hry, hrx: hrx)
        s.effects(top: headTop, rx: hrx, pose: p)
    }

    private func face(_ s: inout Sketch, _ p: Pose, ex: Int, ey: Int, hcy: Double, hry: Double, hrx: Double) {
        for side in [-1, 1] {
            let x = mirror(ex, side) + p.look
            switch p.eyes {
            case .open:
                disc(&s, x: x, y: ey, r: 2, color: Sketch.pupil)
                for (dx, dy) in [(-1, -1), (0, -1), (-1, 0)] { s.put(x + dx, ey + dy, Sketch.white) }
                s.put(x + 1, ey + 1, Sketch.shade)               // 珍珠下緣的反光
            case .closed:
                for (dx, dy) in [(-2, 0), (-1, 1), (0, 1), (1, 1), (2, 0)] { s.put(x + dx, ey + dy, Sketch.pupil) }
            case .wide:
                disc(&s, x: x, y: ey, r: 2, color: Sketch.white)
                for dy in -1...1 { for dx in -1...1 { s.put(x + dx, ey + dy, Sketch.pupil) } }
                s.put(x - 1, ey - 1, Sketch.white)
            }
            for dx in 0...1 {
                let bx = mirror(ex + 1 + dx, side) + p.look, by = ey + 4
                if s.isBody(bx, by) { s.put(bx, by, Sketch.blush) }
            }
        }
        // 寬寬的微笑，嘴角在眼睛正下方
        let my = Int(floor(hcy + hry * 0.3))
        for y in (my + 1)..<(S - 1) {   // 淺色的下巴
            for x in 1..<(S - 1) {
                let dx = (Double(x) + 0.5 - s.cx) / (hrx * 0.72), dy = (Double(y) + 0.5 - hcy) / (hry * 0.95)
                if dx * dx + dy * dy <= 1 { s.put(x, y, Sketch.accent) }
            }
        }
        for side in [-1, 1] {
            if p.exclaim {
                for dy in 0...1 { s.put(mirror(0, side), my - 1 + dy, Sketch.outline) }
            } else {
                let w = max(3, Int(hrx * 0.5))
                for dx in 0...w { s.put(mirror(dx, side) + p.look, dx == w ? my - 1 : my, Sketch.outline) }
            }
        }
    }

    /// 從中線往外數第 dx 格；side 是 -1 左、1 右。
    private func mirror(_ dx: Int, _ side: Int) -> Int { side < 0 ? 17 - dx : 18 + dx }

    private func disc(_ s: inout Sketch, x: Int, y: Int, r: Int, color: UInt8) {
        for dy in -r...r { for dx in -r...r where abs(dx) + abs(dy) < r * 2 { s.put(x + dx, y + dy, color) } }
    }

    private func ellipse(_ s: inout Sketch, cy: Double, rx: Double, ry: Double, bottom: Int, color: UInt8) {
        for y in 1...bottom {
            for x in 1..<(S - 1) {
                let dx = (Double(x) + 0.5 - s.cx) / rx, dy = (Double(y) + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1 { s.put(x, y, color) }
            }
        }
    }

    /// 往上伸的手，三根指頭的末端是圓吸盤。
    private func hand(_ s: inout Sketch, x: Int, y: Int, side: Int, armTo: Int) {
        for yy in y...max(y, armTo) { for dx in 0...1 { s.put(mirror(x + dx, side), yy, Sketch.body) } }
        for (dx, dy, c) in [(-1, -1, Sketch.body), (2, -1, Sketch.body), (0, -1, Sketch.body), (1, -1, Sketch.body),
                            (-2, -2, Sketch.light), (3, -2, Sketch.light), (0, -2, Sketch.body), (1, -2, Sketch.body),
                            (0, -3, Sketch.light), (1, -3, Sketch.light)] {
            s.put(mirror(x + dx, side), y + dy, c)
        }
    }
}

// MARK: - 縮成球滾動

/// 圓滾滾的球：身體的光影固定不轉，耳朵、尾巴、臉跟著角度轉。
/// feature 收到「球本身座標」（往上為 0 度、順時針為正）並回傳要畫的顏色，nil 代表不畫。
struct Ball {
    static let r = 7.5
    static var radius: Double { r }
    static let cx = 18.0
    static let cy = Double(S - 2) + 0.5 - r + 0.5

    struct Local { let x: Double, y: Double, d: Double, a: Double }

    static func draw(_ angle: Double, into s: inout Sketch, feature: (Local, UInt8) -> UInt8?) {
        let c = cos(angle), sn = sin(angle)
        for y in 1..<(S - 1) {
            for x in 1..<(S - 1) {
                let dx = Double(x) + 0.5 - cx, dy = Double(y) + 0.5 - cy
                let d = hypot(dx, dy)
                guard d <= r + 2.5 else { continue }
                // 畫面座標轉回球本身的座標
                let lx = dx * c + dy * sn, ly = -dx * sn + dy * c
                var a = atan2(lx, -ly)
                if a < 0 { a += 2 * .pi }
                var base: UInt8 = 0
                if d <= r {
                    base = Sketch.body
                    if (dx * 0.5 + dy * 0.8) / r > 0.55 { base = Sketch.shade }
                    if dx / r > -0.62, dx / r < -0.22, dy / r > -0.72, dy / r < -0.32 { base = Sketch.light }
                }
                let out = feature(Local(x: lx, y: ly, d: d, a: a), base) ?? base
                if out != 0 { s.put(x, y, out) }
            }
        }
    }

    /// 兩個角度的差，落在 -π...π。
    static func diff(_ a: Double, _ b: Double) -> Double {
        var v = (a - b).truncatingRemainder(dividingBy: 2 * .pi)
        if v > .pi { v -= 2 * .pi }
        if v < -.pi { v += 2 * .pi }
        return v
    }

    /// 開心瞇起來的 ^ ^ 眼睛
    static func happyEye(_ p: Local, centerX: Double, peakY: Double) -> Bool {
        let ex = abs(p.x) - centerX
        return abs(ex) <= 1.1 && abs(p.y - (peakY + abs(ex) * 0.9)) < 0.5
    }
}

extension Cat {
    func drawBall(_ angle: Double, into s: inout Sketch) {
        let r = Ball.r
        Ball.draw(angle, into: &s) { p, base in
            if p.d > r {
                for e in [-0.5, 0.5] where abs(Ball.diff(p.a, e)) < 0.24 * (1 - (p.d - r) / 2.2) && p.d < r + 2.2 {
                    return Sketch.body                                          // 尖耳朵
                }
                if p.a > 3.5, p.a < 5.3, p.d < r + 1.4 { return Sketch.shade }   // 捲在身上的尾巴
                return nil
            }
            for e in [-0.5, 0.5] where abs(Ball.diff(p.a, e)) < 0.12 && p.d > r - 1.2 { return Sketch.accent }
            if Ball.happyEye(p, centerX: 2.5, peakY: -1.2) { return Sketch.pupil }
            if pow(abs(p.x) - 3.6, 2) + pow(p.y - 1.4, 2) < 0.5 { return Sketch.blush }
            if p.x * p.x + pow(p.y - 0.8, 2) < 0.45 { return Sketch.accent }    // 鼻子
            if abs(p.x) < 0.6, p.y > -5.6, p.y < -4.0 { return Sketch.shade }   // 額頭的虎斑
            if abs(abs(p.x) - 1.8) < 0.5, p.y > -5.2, p.y < -4.4 { return Sketch.shade }
            return base
        }
    }
}

extension Dog {
    func drawBall(_ angle: Double, into s: inout Sketch) {
        let r = Ball.r
        Ball.draw(angle, into: &s) { p, base in
            if p.d > r {
                if abs(Ball.diff(p.a, 4.5)) < 0.2, p.d < r + 1.6 { return Sketch.body }   // 短尾巴
                return nil
            }
            for e in [-1.25, 1.25] where abs(Ball.diff(p.a, e)) < 0.38 && p.d > r - 3.2 {
                return Sketch.accent                                            // 兩側的大垂耳
            }
            if p.x * p.x + pow(p.y - 1.0, 2) < 0.6 { return Sketch.pupil }      // 鼻子
            if p.x * p.x / 5.5 + pow(p.y - 1.9, 2) / 3.2 < 1 { return Sketch.light }   // 口鼻
            if Ball.happyEye(p, centerX: 2.6, peakY: -1.6) { return Sketch.pupil }
            if pow(abs(p.x) - 4, 2) + pow(p.y - 1.2, 2) < 0.5 { return Sketch.blush }
            return base
        }
    }
}
