import Foundation

/// 嘲諷的情境。名稱就是 roasts.json 裡的分類，改名會讓使用者的檔案對不上。
enum RoastSituation: String, CaseIterable {
    case idle = "發呆", lateNight = "深夜", switching = "一直切換", longUse = "用太久"
    case busyCPU = "電腦很忙", eventSoon = "行程快到了", weekendWork = "週末工作"
    case browser = "瀏覽器", code = "寫程式", chat = "聊天", media = "影音", office = "文書", game = "遊戲"
    case general = "通用"

    /// 目前符合的情境；人不在電腦前時，其他情境都沒有意義。
    static func matching(_ s: UsageState) -> [RoastSituation] {
        if s.idleMinutes >= 3 { return [.idle] }
        var r: [RoastSituation] = [.general]
        if s.hour < 5 { r.append(.lateNight) }
        if s.switches >= 15 { r.append(.switching) }
        if s.app != nil, s.minutesInApp >= 60 { r.append(.longUse) }
        if let c = s.cpu, c >= 80 { r.append(.busyCPU) }
        if let m = s.minutesToEvent, m <= 30 { r.append(.eventSoon) }
        if s.isWeekend, s.category?.isWork == true { r.append(.weekendWork) }
        switch s.category {
        case .browser: r.append(.browser)
        case .code: r.append(.code)
        case .chat: r.append(.chat)
        case .media: r.append(.media)
        case .office: r.append(.office)
        case .game: r.append(.game)
        case nil: break
        }
        return r
    }
}

/// 嘲諷詞庫，存在 roasts.json：分類對應一串句子，可自行增刪。
/// 句子裡可以用 {App}、{多久}、{次數}、{發呆}、{幾點}、{CPU}、{行程}，說的時候會換成當下的狀態。
final class RoastStore {
    private let file = LineFile<[String: [String]]>(name: "roasts.json")
    private(set) var lines: [String: [String]] = [:]
    var fileURL: URL { file.url }

    /// 回傳 false 代表檔案存在但格式有誤。
    @discardableResult
    func load() -> Bool {
        let isNew = !file.exists
        guard var all = file.load(defaults: Self.defaults) else { return false }
        let delivered = isNew ? Self.packs.count : Settings.roastPacksDelivered
        if delivered < Self.packs.count {
            all = Self.adding(Self.packs[max(0, delivered)...], to: all)
            // 存檔失敗就不記，下次啟動再補
            if file.save(all) { Settings.roastPacksDelivered = Self.packs.count }
        } else if isNew, file.exists {
            Settings.roastPacksDelivered = delivered
        }
        lines = all.mapValues { $0.filter { !$0.isBlank } }
        return true
    }

    /// 把新的內建句子接在使用者的詞庫後面；已經有的不重複加，使用者改過的內容不動。
    static func adding(_ packs: ArraySlice<[String: [String]]>, to lines: [String: [String]]) -> [String: [String]] {
        packs.reduce(lines) { result, pack in
            result.merging(pack) { old, new in old + new.filter { !old.contains($0) } }
        }
    }

    func random(for state: UsageState) -> String? {
        var recent = Settings.recentRoasts
        defer { Settings.recentRoasts = recent }
        return Self.pick(from: lines, state: state, recent: &recent)
    }

    /// 先挑情境再挑句子；每個情境各自記住最近說過的，避免重複。
    static func pick(from lines: [String: [String]], state: UsageState, recent: inout [String: [String]]) -> String? {
        // 填不出來的句子（例如不知道目前是哪個 App）先排除
        let usable = lines.mapValues { $0.filter { fill($0, state) != nil } }
        guard let key = RoastSituation.matching(state).map(\.rawValue)
            .filter({ usable[$0]?.isEmpty == false }).randomElement() else { return nil }
        return QuoteStore.pick(from: usable[key]!, recent: &recent[key, default: []]).flatMap { fill($0, state) }
    }

    /// 把 {App} 這類記號換成當下的狀態；缺資料時回傳 nil。
    static func fill(_ line: String, _ s: UsageState) -> String? {
        let values: [(String, String?)] = [
            ("{多久}", Strings.duration(minutes: s.minutesInApp)),
            ("{次數}", String(s.switches)),
            ("{發呆}", Strings.duration(minutes: s.idleMinutes)),
            ("{幾點}", Strings.hour(s.hour)),
            ("{CPU}", s.cpu.map { "\(Int($0.rounded()))%" }),
            ("{行程}", s.minutesToEvent.map { Strings.duration(minutes: $0) }),
            ("{App}", s.app),   // 最後才換，App 名稱裡的字不會再被當成記號
        ]
        var out = line
        for (mark, value) in values where out.contains(mark) {
            guard let value else { return nil }
            out = out.replacingOccurrences(of: mark, with: value)
        }
        return out.trimmingCharacters(in: .whitespaces)
    }

    /// 依版本分批的內建句子。要增加句子時，在最後面加一批，不要改舊的，已經有詞庫檔的使用者才收得到。
    static let packs = [pack1, pack2]
    static let defaults = adding(packs[...], to: [:])

    static let pack1: [String: [String]] = [
        "發呆": [
            "{發呆}沒動了。你是在思考，還是單純當機？",
            "螢幕亮了{發呆}給空氣看，電費都比你有貢獻。",
            "{發呆}沒碰鍵盤，專案進度倒是跟平常一模一樣呢。",
            "人不見{發呆}了，奇怪，產能居然沒有下降。",
            "你離開{發呆}，是我今天看過你最有效率的決定。",
            "{發呆}沒動靜，連螢幕保護程式都比你認真上班。",
        ],
        "深夜": [
            "{幾點}了還不睡，白天的你到底都在忙什麼？",
            "{幾點}寫的東西，明天的你會跪著重寫。",
            "熬夜不會讓你變強，只會讓你明天的藉口變多。",
            "{幾點}還醒著，不是因為你努力，是因為你白天在混。",
            "這個時間還開著 {App}，成功人士在睡覺，你在補白天的洞。",
            "別感動了，{幾點}不睡不叫拚命，叫時間管理失敗。",
        ],
        "一直切換": [
            "10 分鐘切換 {次數} 次 App，你是在工作還是在逛夜市？",
            "切換了 {次數} 次，一件事都沒做完，這也是一種天分。",
            "{次數} 次了，金魚看到你的專注力都覺得自己有救。",
            "你不是多工，你只是同時搞砸好幾件事。",
            "視窗換了 {次數} 次，要不要順便換個腦袋？",
            "再切下去，Command 鍵都要申請職業傷害了。",
        ],
        "用太久": [
            "{App} 開了{多久}，成果呢？拿出來讓我笑一下。",
            "盯著 {App}{多久}了，它要是會說話，第一句就是叫你滾去休息。",
            "{多久}了，你跟 {App} 的關係比跟進度的關係還穩定。",
            "在 {App} 耗了{多久}，換成別人早就下班了。",
            "{多久}過去了，{App} 沒壞，壞的是你的效率。",
            "坐了{多久}，椅子都比你有存在感。",
        ],
        "電腦很忙": [
            "CPU {CPU}，這房間裡總算有一個在認真工作的。",
            "電腦燒到 {CPU}，你的腦袋大概還在 3%。",
            "CPU 已經 {CPU} 了，它在拚命，你在旁邊看。",
            "風扇轉那麼大聲，是在替你的程式碼哭。",
            "CPU {CPU}，它上輩子到底欠你什麼？",
        ],
        "行程快到了": [
            "再{行程}就有行程，你那副沒準備的樣子我都不忍心看。",
            "剩{行程}。別慌，反正你準備不準備，結果都差不多。",
            "{行程}後就要上場了，你的準備進度是「相信船到橋頭自然直」嗎？",
            "還有{行程}，剛好夠你想一個像樣的藉口。",
            "{行程}後有行程，你還在 {App}？心臟真大，可惜腦容量沒跟上。",
        ],
        "週末工作": [
            "週末還在開 {App}，平日的你是做了什麼虧心事？",
            "別人週末有生活，你週末有 {App}，也算是有伴啦。",
            "週末加班不叫上進，叫平日沒做完。",
            "放假還在工作，老闆不會感動，只會習慣。",
            "週末都貼進去了，進度還是這樣，我都替你尷尬。",
        ],
        "瀏覽器": [
            "又在 {App} 查資料？你自己信嗎？",
            "分頁開那麼多，看完的有一個嗎？",
            "書籤存了一堆，知識一個都沒進腦袋。",
            "你在 {App} 滑掉的時間，夠別人學會一門外語了。",
            "開 {App} 說要找答案，十分鐘後連問題都忘了吧。",
            "網路上什麼都有，就是沒有你的自制力。",
        ],
        "寫程式": [
            "這段程式碼能跑，全靠電腦人太好。",
            "你不是在除錯，你是在幫 bug 搬家。",
            "寫得很好，下次別寫了。",
            "{App} 開著很專業，可惜 {App} 不會幫你長出實力。",
            "三個月後看到這段程式碼，你會想找作者算帳，然後發現就是你。",
            "你的註解跟你的人生規劃一樣，都寫著「之後再處理」。",
            "AI 寫的比你好，AI 改的也比你好，那你坐在這裡是負責呼吸嗎？",
            "編譯過了就在高興，你的標準跟地板一樣高。",
        ],
        "聊天": [
            "訊息回那麼快，工作怎麼不見你這麼積極？",
            "在 {App} 上能言善道，開會時就變成啞巴。",
            "又在聊天？你的進度已讀不回很久了。",
            "聊得很開心嘛，死線也很開心，它又靠近你一步了。",
            "如果打字聊天能算 KPI，你早就升官了。",
            "對方只回「哈哈」，就是在叫你滾回去工作。",
        ],
        "影音": [
            "說要放鬆一下，你什麼時候緊繃過？",
            "開 {App} 找靈感？靈感看到你都繞路走。",
            "配樂都準備好了，正片呢？你的工作什麼時候開演？",
            "「再五分鐘就好」，這句話你今天說第幾次了？",
            "{App} 的演算法比你還清楚，你今天不會做正事。",
        ],
        "文書": [
            "字型調了半天，內容還是一樣空。",
            "這份文件最有內容的地方，是頁碼。",
            "開著 {App} 發愣，它不會因為同情你就自己寫完。",
            "檔名又要取「最終版_真的最終_v7」了是吧？",
            "寫那麼長，重點呢？喔，原來沒有。",
            "你的報告很適合睡前看，三行就見效。",
        ],
        "遊戲": [
            "遊戲裡拯救世界，現實中連待辦清單都救不了。",
            "在 {App} 裡升級得很勤，本人倒是一直卡在新手村。",
            "打得很認真嘛，原來你是會認真的。",
            "輸了別怪隊友，你才是大家的共同難關。",
            "遊戲可以重來，你的死線不行。",
        ],
        "通用": [
            "你今天的產值，我不用手指都數得出來：零。",
            "看你工作，我終於懂什麼叫歲月靜好，什麼都沒發生。",
            "大家都叫我小廢物，我看這個位子該讓給你了。",
            "我在桌面走來走去，移動的距離都比你的進度多。",
            "你不是沒有潛力，你是把它藏得太好，連你自己都找不到。",
            "別灰心，你至少還能當別人的負面教材。",
            "你的待辦清單不是清單，是許願池。",
            "努力不一定會成功，但你可以放心，你又沒努力。",
            "拖到最後一刻才動手，你管這個叫策略？",
            "我是一堆像素，你是一個大活人，結果我們今天的貢獻一樣多。",
        ],
    ]
}
