import Foundation

/// 隨機台詞，存在 ~/Library/Application Support/DeskOcto/quotes.json（字串陣列，可自行增刪）。
final class QuoteStore {
    private(set) var quotes: [String] = []
    let fileURL: URL
    private var last: String?

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        fileURL = base.appendingPathComponent("DeskOcto", isDirectory: true).appendingPathComponent("quotes.json")
    }

    /// 回傳 false 代表檔案存在但格式有誤。
    @discardableResult
    func load() -> Bool {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            quotes = Self.defaults
            save()
            return true
        }
        guard let data = try? Data(contentsOf: fileURL),
              let list = try? JSONDecoder().decode([String].self, from: data) else { return false }
        quotes = list.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return true
    }

    /// 隨機挑一句，不跟上一句重複。
    func random() -> String? {
        let pool = quotes.count > 1 ? quotes.filter { $0 != last } : quotes
        last = pool.randomElement()
        return last
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
            try enc.encode(quotes).write(to: fileURL, options: .atomic)
        } catch {
            Alerts.show(Strings.errSaveFailed, info: error.localizedDescription)
        }
    }

    /// 周星馳電影的經典台詞（依記憶整理，用字可能和台配版略有出入，可以直接改 quotes.json）。
    static let defaults: [String] = [
        "做人如果沒有夢想，跟鹹魚有什麼分別？",
        "曾經有一份真誠的愛情放在我面前，我沒有珍惜，等到失去的時候才後悔莫及。",
        "如果非要在這份愛上加一個期限，我希望是……一萬年！",
        "我猜中了開頭，卻猜不中這結局。",
        "我的意中人是個蓋世英雄，有一天他會踩著七色雲彩來娶我。",
        "人是人他媽生的，妖是妖他媽生的。",
        "你想要啊？你想要就說嘛，你不說我怎麼知道你想要呢？",
        "愛一個人需要理由嗎？不需要嗎？需要嗎？",
        "那個人樣子好怪喔……他好像一條狗耶。",
        "Only you，能伴我取西經。",
        "其實……我是一個演員。",
        "我養你啊！",
        "努力！奮鬥！",
        "我對你的景仰，有如滔滔江水連綿不絕，又有如黃河氾濫，一發不可收拾。",
        "別人笑我太瘋癲，我笑他人看不穿。",
        "小強！小強你怎麼了小強！",
        "只要有心，人人都可以是食神。",
        "天下武功，無堅不破，唯快不破。",
        "少林功夫好耶，真的好！",
    ]
}
