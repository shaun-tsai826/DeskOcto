import Foundation

/// 隨機台詞，存在 ~/Library/Application Support/DeskOcto/quotes.json（字串陣列，可自行增刪）。
final class QuoteStore {
    private(set) var quotes: [String] = []
    let fileURL: URL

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

    /// 隨機挑一句，避開最近說過的；紀錄會存起來，重新啟動後也不會馬上重複。
    func random() -> String? {
        var recent = Settings.recentQuotes
        defer { Settings.recentQuotes = recent }
        return Self.pick(from: quotes, recent: &recent)
    }

    /// 最近說過的句子（約詞庫的四分之三）不會再被挑到。`recent` 由舊到新排列。
    static func pick(from quotes: [String], recent: inout [String]) -> String? {
        let all = Set(quotes)
        // 使用者可能改過台詞檔，已經刪掉的句子不算
        recent = Array(recent.filter(all.contains).suffix(all.count * 3 / 4))
        guard let quote = all.subtracting(recent).randomElement() else { return nil }
        recent.append(quote)
        return quote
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

    /// 周星馳電影的經典台詞（台配版用字為主，可以直接改 quotes.json）。
    static let defaults: [String] = [
        "我是跟鄉民進來看熱鬧的，只是往前站了一點，我退後就是了！",
        "你打我啊笨蛋！",
        "大人，我還有點餓。",
        "像這種要求，我這輩子都沒見過。",
        "好大的官威啊！",
        "用明朝的劍斬清朝的官？",
        "是不是到公海了～～？已經到公海了～！",
        "你看不見我、你看不見我……",
        "只要我輕輕的一擼，就立刻變成一張皺了的 Ace，因為我還沒發功啊！我一發功，還能變成一隻麻將出來！",
        "同花打不打得過 Full House？",
        "十點鐘以後你不要打來，因為我睡了！",
        "你簡直是下流無恥沒深度兼瞎扯淡，教壞那些後生小輩、敗壞社會的風氣！",
        "空虛、寂寞、覺得冷。",
        "我全都要！",
        "你做人不精、做鬼不靈，投胎不濟，來生定是個菠蘿心！",
        "你是檸檬頭，老鼠眼，鷹勾鼻，八字眉，招風耳，大翻嘴……我要是你，我早就自盡了。",
        "別人笑我太瘋癲，我笑他人看不穿。",
        "小強！小強你怎麼了小強？小強，你不能死啊！",
        "我左青龍，右白虎，老牛在腰間，龍頭在胸口，人擋殺人，佛擋殺佛！",
        "稟夫人，小人本住在蘇州的城邊，家中有屋又有田，生活樂無邊……",
        "紅燒翅膀我喜歡吃～",
        "做人如果沒有夢想，跟鹹魚有什麼分別？",
        "球，不是這樣踢的。",
        "你快點回火星吧，地球是很危險的！",
        "我一秒鐘幾十萬上下，我會跟你去踢球？",
        "少林功夫好耶，真的好！",
        "根本就沒有什麼食神，或者說，人人都是食神。",
        "只要用心，人人都是食神。",
        "爭什麼，摻在一起做成撒尿牛丸啊，笨蛋！",
        "好折凳！折凳的奧妙之處，就在於它可以藏在民居之中，隨手可得……",
        "曾經有一份真摯的愛情擺在我的面前，我沒有珍惜，等到失去的時候才後悔莫及，塵世間最痛苦的事莫過於此。如果上天能夠給我一個再來一次的機會，我會對那個女孩子說三個字：我愛你。如果非要在這份愛上加上一個期限，我希望是……一萬年！",
        "我的意中人是個蓋世英雄，有一天他會踩著七色雲彩來娶我。我猜中了前頭，可是我猜不著這結局。",
        "你看那個人，他好像一條狗喔。",
        "打雷啦，下雨收衣服啊！",
        "人跟妖精都是媽生的，不同的人是人他媽生的，妖是妖他媽生的。你媽貴姓啊？",
        "你想要啊？悟空，你要是想要的話你就說話嘛，你不說我怎麼知道你想要呢？雖然你很有誠意地看著我，可是你還是要跟我說你想要的。",
        "愛一個人需要理由嗎？不需要嗎？需要嗎？不需要嗎？需要嗎？不需要嗎？哎，我是跟你研究研究嘛，幹嘛那麼認真呢？需要嗎？",
        "悟空，你又調皮了！",
        "所以說做妖就像做人一樣，要有仁慈的心，有了仁慈的心，就不再是妖，是人妖。",
        "上天既然安排他能拔出我的紫青寶劍，他一定是個不平凡的人，錯不了！我知道有一天他會在一個萬眾矚目的情況下出現，身披金甲聖衣，腳踏七色雲彩來娶我！",
        "原來那個女孩子在他的心裡面留下了一滴眼淚，我完全可以感受到當時她是多麼的傷心。",
        "跑都跑得那麼帥，我真幸福！",
        "波若波羅蜜！",
        "娘子！快跟牛魔王出來看上帝！",
        "七百八十四次……這個紫霞一定欠你很多錢。",
        "Only you～能伴我取西經～Only you～能殺妖和除魔～",
        "其實……我是一個演員。",
        "我養你啊！",
        "努力！奮鬥！",
        "你以為躲起來就找不到你了嗎？沒有用的！像你這樣出色的男人，無論在什麼地方，都像漆黑中的螢火蟲一樣，那樣的鮮明，那樣的出眾。",
        "我不是針對你，我是說在座的各位，都是垃圾。",
        "我對你的景仰，有如滔滔江水連綿不絕，又有如黃河氾濫，一發不可收拾。",
        "天下武功，無堅不破，唯快不破。",
    ]
}
