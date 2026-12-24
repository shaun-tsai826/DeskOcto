import Foundation

struct StatRow: Equatable {
    var label: String, value: String
    init(_ label: String, _ value: String) { self.label = label; self.value = value }
}

/// 面板上的一區。先把數字變成這個結構，畫面只負責照著畫，所以內容可以直接測試。
struct StatSection: Equatable {
    enum Graphic: Equatable { case none, bar(Double), history([Double]) }

    var icon: PixelIcon
    var title: String
    var value: String
    var rows: [StatRow] = []
    var graphic = Graphic.none

    static func all(from s: SystemSnapshot) -> [StatSection] {
        [cpu(s)] + gpus(s.gpus) + [memory(s.memory), disk(s.disk), battery(s.battery), temperatures(s.temperatures, gpus: s.gpus), network(s.network, speed: s.speed)]
    }

    private static func placeholder<T>(_ r: Reading<T>) -> String {
        r == .failed ? Strings.statUnavailable : Strings.statPending
    }

    private static func cpu(_ s: SystemSnapshot) -> StatSection {
        var u: CPUUsage?
        if case .value(let v) = s.cpu { u = v }
        let text = { (v: Double?) in v.map(StatFormat.percent) ?? Strings.statPending }
        // 沒有數字時也保留三行，面板高度才不會跳動
        return StatSection(icon: .cpu, title: Strings.statCPU,
                           value: u.map { StatFormat.percent($0.total) } ?? placeholder(s.cpu),
                           rows: [StatRow(Strings.statCPUSystem, text(u?.system)),
                                  StatRow(Strings.statCPUUser, text(u?.user)),
                                  StatRow(Strings.statCPUIdle, text(u?.idle))],
                           graphic: .history(s.history.values))
    }

    /// 顯示卡和它的名稱，內顯在上；只有一張時叫「GPU」。
    private static func named(_ list: [GPUInfo]) -> [(title: String, gpu: GPUInfo)] {
        (list.filter { $0.kind == .integrated } + list.filter { $0.kind == .discrete }).map { g in
            (list.count == 1 ? Strings.statGPU : g.kind == .integrated ? Strings.statGPUIntegrated : Strings.statGPUDiscrete, g)
        }
    }

    /// 每張顯示卡一區。溫度放在溫度區。
    private static func gpus(_ r: Reading<[GPUInfo]>) -> [StatSection] {
        guard case .value(let list) = r else {
            return [StatSection(icon: .gpu, title: Strings.statGPU, value: placeholder(r))]
        }
        return named(list).map { title, g in
            StatSection(icon: .gpu, title: title, value: g.usage.map(StatFormat.percent) ?? Strings.statUnavailable,
                        rows: [StatRow(Strings.statGPUName, g.cores.map { Strings.statGPUCores(g.name, $0) } ?? g.name),
                               StatRow(Strings.statGPUMemory, g.memory.map(StatFormat.memory) ?? Strings.statUnavailable)],
                        graphic: g.usage.map(Graphic.bar) ?? .none)
        }
    }

    private static func memory(_ r: Reading<MemoryInfo>) -> StatSection {
        guard case .value(let m) = r else {
            return StatSection(icon: .memory, title: Strings.statMemory, value: placeholder(r))
        }
        return StatSection(icon: .memory, title: Strings.statMemory, value: StatFormat.percent(m.usedPercent),
                           rows: [StatRow(Strings.statMemoryPressure, m.pressure.map(StatFormat.percent) ?? Strings.statUnavailable),
                                  StatRow(Strings.statMemoryApp, StatFormat.memory(m.app)),
                                  StatRow(Strings.statMemoryWired, StatFormat.memory(m.wired)),
                                  StatRow(Strings.statMemoryCompressed, StatFormat.memory(m.compressed))],
                           graphic: .bar(m.usedPercent))
    }

    private static func disk(_ r: Reading<DiskInfo>) -> StatSection {
        guard case .value(let d) = r else {
            return StatSection(icon: .disk, title: Strings.statDisk, value: placeholder(r))
        }
        return StatSection(icon: .disk, title: Strings.statDisk, value: StatFormat.percent(d.usedPercent),
                           rows: [StatRow(Strings.statDiskUsed, StatFormat.disk(d))], graphic: .bar(d.usedPercent))
    }

    private static func battery(_ r: Reading<BatteryInfo>) -> StatSection {
        var s = StatSection(icon: .battery, title: Strings.statBattery, value: placeholder(r))
        guard case .value(let b) = r else { return s }
        switch b {
        case .notInstalled:
            s.value = Strings.statBatteryNone
        case .installed(let percent, let state):
            s.value = "\(percent)%"
            let text: String
            switch state {
            case .charging: text = Strings.statBatteryCharging
            case .onBattery: text = Strings.statBatteryDraining
            case .pluggedIn: text = Strings.statBatteryPlugged
            }
            s.rows = [StatRow(Strings.statBatteryState, text)]
        }
        return s
    }

    private static func temperatures(_ r: Reading<TemperatureInfo>, gpus: Reading<[GPUInfo]>) -> StatSection {
        var s = StatSection(icon: .temperature, title: Strings.statTemperature, value: placeholder(r))
        guard case .value(let t) = r else { return s }
        let text = { (v: Double?) in v.map(StatFormat.temperature) ?? Strings.statUnavailable }
        var list: [GPUInfo] = []
        if case .value(let v) = gpus { list = v }
        // 平均只算晶片（CPU、GPU）；風扇旁量到的是散熱片，通常比較低，混在一起會看不出晶片多熱
        let chips = ([t.cpu] + list.map(\.temperature)).compactMap { $0 }
        if t.fans == .unsupported, chips.isEmpty, !list.contains(where: \.isAsleep) {
            s.value = Strings.statTemperatureUnsupported
            return s
        }
        s.value = chips.isEmpty ? Strings.statUnavailable
            : Strings.statTemperatureAverage(chips.reduce(0, +) / Double(chips.count))
        s.rows = [StatRow(Strings.statTemperatureCPU, text(t.cpu))]
            + named(list).map { StatRow($0.title, $0.gpu.isAsleep ? Strings.statGPUAsleep : text($0.gpu.temperature)) }
        switch t.fans {
        case .installed(let left?, let right?):   // 都讀得到時，單位只寫一次
            s.rows.append(StatRow(Strings.statFans, StatFormat.temperatures(left, right)))
        case .installed(let left, let right):
            s.rows.append(StatRow(Strings.statFans, "\(text(left)) / \(text(right))"))
        case .unsupported: break
        case nil: s.rows.append(StatRow(Strings.statFans, Strings.statUnavailable))
        }
        return s
    }

    private static func network(_ r: Reading<NetworkInfo>, speed: NetworkSpeed?) -> StatSection {
        var s = StatSection(icon: .network, title: Strings.statNetwork, value: placeholder(r))
        guard case .value(let n) = r else { return s }
        guard case .connected(let link) = n else {
            s.value = Strings.statNetworkNone
            return s
        }
        switch link.kind {
        case .wifi: s.value = Strings.statNetworkWiFi
        case .ethernet: s.value = Strings.statNetworkEthernet
        case .vpn: s.value = Strings.statNetworkVPN
        case .other: s.value = Strings.statNetworkOther
        }
        s.rows = [StatRow(Strings.statNetworkIP, link.ip ?? Strings.statUnavailable),
                  StatRow(Strings.statNetworkUp, speed.map { StatFormat.speed($0.upload) } ?? Strings.statPending),
                  StatRow(Strings.statNetworkDown, speed.map { StatFormat.speed($0.download) } ?? Strings.statPending)]
        return s
    }
}

/// 12×12 的單色像素圖示，「#」是有顏色的格子。
enum PixelIcon: CaseIterable {
    case cpu, gpu, memory, disk, battery, temperature, network

    var rows: [String] {
        switch self {
        case .cpu: return [
            "..#.#.#.#...", ".##########.", ".#........#.", "##.######.##", ".#.#....#.#.", "##.#....#.##",
            ".#.#....#.#.", "##.######.##", ".#........#.", ".##########.", "..#.#.#.#...", "............"]
        case .gpu: return [
            "#...........", "##..........", ".##########.", ".#........#.", ".#..###...#.", ".#.#...#..#.",
            ".#.#.#.#..#.", ".#.#...#..#.", ".#..###...#.", ".##########.", ".#.#.#.#....", "............"]
        case .memory: return [
            "............", "############", "#..........#", "#.##.##.##.#", "#.##.##.##.#", "#.##.##.##.#",
            "#..........#", "############", ".#.#.##.#.#.", ".#.#.##.#.#.", "............", "............"]
        case .disk: return [
            "............", "..########..", ".#........#.", ".#........#.", "#..........#", "############",
            "#..........#", "#.......##.#", "#..........#", "############", "............", "............"]
        case .battery: return [
            "............", "............", "###########.", "#.........#.", "#.##.##...##", "#.##.##...##",
            "#.##.##...##", "#.##.##...##", "#.........#.", "###########.", "............", "............"]
        case .temperature: return [
            "....###.....", "...#...#.##.", "...#.#.#....", "...#.#.#.##.", "...#.#.#....", "...#.#.#.##.",
            "...#.#.#....", "..#.###.#...", "..#.###.#...", "..#.###.#...", "...#...#....", "....###....."]
        case .network: return [
            "............", "...######...", ".##......##.", "#..........#", "...######...", "..#......#..",
            "............", "....####....", "............", ".....##.....", ".....##.....", "............"]
        }
    }
}
