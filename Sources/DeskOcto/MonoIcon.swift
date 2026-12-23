import AppKit

/// 選單列圖示的樣式。
enum IconStyle: String, CaseIterable {
    case color, mono

    var name: String { self == .color ? Strings.iconStyleColor : Strings.iconStyleMono }
}

/// 白色 8bit 圖示：專為選單列的小尺寸重畫，每格 1pt，伸縮分成 5 格。
/// `#` 是白色，`.` 是透明。新增寵物時在 `all` 加一份；沒有加的寵物會沿用彩色圖示。
struct MonoIcon {
    static let width = 16, height = 17    // 所有姿勢共用的畫布，圖示寬度才不會變
    static let levels = [2, 1, 0, -1, -2] // 拉長兩格 → 靜止 → 壓扁兩格
    private static let pixelsPerCell = 4  // 先放大再交給系統縮小，Retina 螢幕上才銳利

    let rows: [String]
    let repeated: [Int]   // 拉長時依序重複的列
    let removed: [Int]    // 壓扁時依序拿掉的列
    let narrowed: [Int]   // 拉到最長時拿掉的欄
    let widened: [Int]    // 壓到最扁時重複的欄

    /// 某個伸縮程度的圖案，每一列一個字串。
    func grid(level: Int) -> [String] {
        var order = Array(rows.indices)
        if level > 0 {
            for r in repeated.prefix(level) { order.insert(r, at: order.firstIndex(of: r)!) }
        } else {
            for r in removed.prefix(-level) { order.remove(at: order.firstIndex(of: r)!) }
        }
        return order.map { r in
            String(rows[r].enumerated().flatMap { x, c -> [Character] in
                if level == 2, narrowed.contains(x) { return [] }
                return level == -2 && widened.contains(x) ? [c, c] : [c]
            })
        }
    }

    /// 畫成範本圖：深色選單列顯示白色，淺色選單列由系統自動變成黑色。
    func image(level: Int) -> NSImage {
        let size = NSSize(width: Self.width, height: Self.height), n = Self.pixelsPerCell
        guard let ctx = CGContext(data: nil, width: Self.width * n, height: Self.height * n, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return NSImage(size: size) }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        let grid = grid(level: level)
        for (y, row) in grid.reversed().enumerated() {   // CGContext 的原點在左下角，圖案貼齊底部
            let left = (Self.width - row.count) / 2
            for (x, c) in row.enumerated() where c == "#" {
                ctx.fill(CGRect(x: (left + x) * n, y: y * n, width: n, height: n))
            }
        }
        guard let cg = ctx.makeImage() else { return NSImage(size: size) }
        let image = NSImage(cgImage: cg, size: size)
        image.isTemplate = true
        return image
    }

    static let all: [String: MonoIcon] = [
        "octopus": MonoIcon(rows: [
            "....######....",
            "..##########..",
            ".############.",
            "##############",
            "##############",
            "###..####..###",
            "###..####..###",
            "##############",
            "##############",
            ".##.##..##.##.",
            "##..##..##..##",
            "#..##....##..#",
        ], repeated: [3, 8], removed: [8, 3], narrowed: [6, 7], widened: [6, 7]),
        "jellyfish": MonoIcon(rows: [
            "....######....",
            "..##########..",
            ".############.",
            "##############",
            "###..####..###",
            "###..####..###",
            "##############",
            "#.##.####.##.#",
            "..#..#..#..#..",
            ".#..#....#..#.",
            "..#..#..#..#..",
            ".#..#....#..#.",
        ], repeated: [3, 6], removed: [3, 10], narrowed: [6, 7], widened: [6, 7]),
        "slime": MonoIcon(rows: [
            "......##......",
            ".....####.....",
            "...########...",
            "..##..######..",
            ".##.#########.",
            ".############.",
            "####..##..####",
            "####..##..####",
            "##############",
            ".############.",
        ], repeated: [5, 8], removed: [1, 4], narrowed: [1, 12], widened: [6, 7]),
        "squid": MonoIcon(rows: [
            ".....##.....",
            "....####....",
            "...######...",
            ".##########.",
            "############",
            ".##########.",
            "...######...",
            "..########..",
            "..#..##..#..",
            "..#..##..#..",
            "..########..",
            "..########..",
            "..#.#..#.#..",
            ".#..#..#..#.",
            ".#...##...#.",
        ], repeated: [7, 10], removed: [11, 6], narrowed: [], widened: [5, 6]),
        "cat": MonoIcon(rows: [
            ".#......#.....",
            ".##....##.....",
            ".########.....",
            "##########..##",
            "##..##..##...#",
            "##..##..##...#",
            "####..####..##",
            ".########..##.",
            "..##########..",
            ".##########...",
            ".##########...",
            ".##.####.##...",
        ], repeated: [9, 10], removed: [10, 9], narrowed: [], widened: [4, 5]),
        "dog": MonoIcon(rows: [
            "...########...",
            ".############.",
            "##.########.##",
            "##.#..##..#.##",
            "##.#..##..#.##",
            "##.########.##",
            "##.###..###.##",
            "...########...",
            "..##########..",
            "..##########..",
            "..##.####.##..",
        ], repeated: [8, 9], removed: [9, 5], narrowed: [], widened: [6, 7]),
        "frog": MonoIcon(rows: [
            "..###....###..",
            ".#####..#####.",
            ".##.##..##.##.",
            ".############.",
            "##############",
            "##.########.##",
            "###........###",
            ".############.",
            "..##########..",
            "##.########.##",
            "##.##.##.##.##",
            "##.##....##.##",
        ], repeated: [8, 4], removed: [8, 4], narrowed: [], widened: [6, 7]),
    ]
}
