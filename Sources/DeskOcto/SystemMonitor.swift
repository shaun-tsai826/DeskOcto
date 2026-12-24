import Foundation

/// 一項資訊目前的狀況。
enum Reading<T: Equatable>: Equatable {
    case pending    // 還沒有結果
    case failed     // 讀取失敗
    case value(T)

    init(_ v: T?) { self = v.map(Reading.value) ?? .failed }
}

/// 某個時間點的所有系統資訊，只放在記憶體裡，不存檔。
struct SystemSnapshot: Equatable {
    var cpu: Reading<CPUUsage> = .pending
    var history = UsageHistory()
    var gpus: Reading<[GPUInfo]> = .pending
    var memory: Reading<MemoryInfo> = .pending
    var disk: Reading<DiskInfo> = .pending
    var battery: Reading<BatteryInfo> = .pending
    var temperatures: Reading<TemperatureInfo> = .pending
    var network: Reading<NetworkInfo> = .pending
    var speed: NetworkSpeed?
}

/// 每 2 秒取樣一次。平常只讀 CPU（給圖示動畫用），面板打開時才讀其他各區。
final class SystemMonitor {
    static let interval: TimeInterval = 2

    private(set) var snapshot = SystemSnapshot()
    var onUpdate: ((SystemSnapshot) -> Void)?

    private let reader: SystemReading
    private let now: () -> TimeInterval
    private var timer: Timer?
    private var lastTicks: CPUTicks?
    private var lastLink: (link: NetworkLink, time: TimeInterval)?

    init(reader: SystemReading = MacSystemReader(),
         now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.reader = reader
        self.now = now
    }

    /// 面板是否開著。打開的當下先讀一次，不用等 2 秒。
    var isDetailed = false {
        didSet {
            guard isDetailed != oldValue else { return }
            lastLink = nil          // 不拿上次打開面板時的舊數字來算速度
            snapshot.speed = nil
            guard isDetailed else { return }
            readDetails()
            onUpdate?(snapshot)
            // 顯示卡回報的是「上次讀取到現在」的平均使用率，緊接著再讀會得到假的 0%，所以重新算 2 秒
            timer?.fireDate = Date(timeIntervalSinceNow: Self.interval)
        }
    }

    var nextSample: Date? { timer?.fireDate }

    func start() {
        guard timer == nil else { return }
        sample()
        let t = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in self?.sample() }
        t.tolerance = 0.2                   // 讓系統可以和其他工作一起處理，比較省電
        RunLoop.main.add(t, forMode: .common)   // 選單開著時也繼續更新
        timer = t
    }

    func sample() {
        readCPU()
        if isDetailed { readDetails() }
        onUpdate?(snapshot)
    }

    private func readCPU() {
        guard let ticks = reader.cpuTicks() else {
            lastTicks = nil
            snapshot.cpu = .failed
            return
        }
        if let last = lastTicks, let usage = CPUUsage.between(last, ticks) {
            snapshot.cpu = .value(usage)
            snapshot.history.append(usage.total)
        } else if snapshot.cpu == .failed {
            snapshot.cpu = .pending
        }
        lastTicks = ticks
    }

    private func readDetails() {
        snapshot.gpus = Reading(reader.gpus())
        snapshot.memory = Reading(reader.memory())
        snapshot.disk = Reading(reader.disk())
        snapshot.battery = Reading(reader.battery())
        snapshot.temperatures = Reading(reader.temperatures())
        let network = reader.network()
        snapshot.network = Reading(network)
        guard case .connected(let link)? = network else {
            lastLink = nil
            snapshot.speed = nil
            return
        }
        let time = now()
        snapshot.speed = NetworkSpeed.between(lastLink?.link, link, seconds: time - (lastLink?.time ?? time))
        lastLink = (link, time)
    }
}
