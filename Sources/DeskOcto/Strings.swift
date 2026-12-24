import Foundation

/// 所有顯示給使用者的文字集中在這裡。
enum Strings {
    // 選單列
    static let menuBringBack = "叫小廢物回來"
    static let menuHide = "叫小廢物去躲起來"
    static func menuFoundCount(_ n: Int) -> String { "捉迷藏：找到 \(n) 次" }
    static let menuLaunchersHeader = "啟動項目"
    static let menuNoLaunchers = "（還沒有項目）"
    static let menuRemove = "移除項目"
    static let menuAddApp = "新增 App…"
    static let menuAddURL = "新增網址…"
    static let menuOpenConfig = "用文字編輯打開設定檔"
    static let menuReloadConfig = "重新載入設定檔"
    static let menuQuit = "結束 DeskOcto"
    static let menuPet = "更換寵物"
    static let menuSayNow = "說句話"
    static let menuChatter = "隨機說話"
    static let menuChatFrequency = "說話頻率"
    static let chatRare = "偶爾（20～40 分鐘）"
    static let chatNormal = "普通（5～10 分鐘）"
    static let chatOften = "常常（2～4 分鐘）"
    static let chatNonstop = "唐僧（30～60 秒）"
    static let menuRoast = "嘲諷模式"
    static let menuReminders = "行程提醒"
    static let menuLoadAnimation = "負載動畫"
    static let menuLoginItem = "登入時自動啟動"
    static let menuIconStyle = "圖示樣式"
    static let iconStyleColor = "彩色"
    static let iconStyleMono = "白色 8bit"
    static let menuToday = "今天有什麼行程？"
    static let menuOpenQuotes = "用文字編輯打開台詞檔"
    static let menuOpenRoasts = "用文字編輯打開嘲諷詞庫"

    // 說話與行程
    static let noQuotes = "……（台詞檔是空的）"
    static let noRoasts = "……（嘲諷詞庫是空的，算你走運）"
    static func duration(minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return " \(m) 分鐘" }
        return m == 0 ? " \(h) 小時" : " \(h) 小時 \(m) 分鐘"
    }
    static func hour(_ h: Int) -> String {
        h < 5 ? "半夜 \(h == 0 ? 12 : h) 點" : " \(h) 點"
    }
    static let untitledEvent = "（沒有標題的行程）"
    static let noEventsToday = "今天沒有行程，可以當一條快樂的鹹魚。"
    static func nextEvent(time: String, title: String) -> String { "下一個行程：\(time) \(title)" }
    static func reminder(minutes: Int, title: String) -> String { "\(minutes) 分鐘後：\(title)！" }
    static func todaySummary(count: Int, time: String, title: String) -> String {
        "今天有 \(count) 個行程，下一個是 \(time) \(title)"
    }
    static func todaySummaryNoneLeft(count: Int) -> String { "今天的 \(count) 個行程都結束了，辛苦了！" }
    static let calendarDenied = "小廢物沒有讀取行事曆的權限"
    static let calendarDeniedInfo = "請到「系統設定 → 隱私權與安全性 → 行事曆」允許 DeskOcto，再回來開啟「行程提醒」。"
    static let menuSize = "大小"
    static let sizeSmall = "小"
    static let sizeMedium = "中"
    static let sizeLarge = "大"

    // 寵物名稱
    static let petOctopus = "章魚"
    static let petJellyfish = "水母"
    static let petSlime = "史萊姆"
    static let petSquid = "小魷魚"
    static let petCat = "貓"
    static let petDog = "狗"
    static let petFrog = "巧克力蛙"

    // 環形選單
    static let ringAdd = "新增"

    // 新增項目
    static let addAppPrompt = "加入"
    static let addURLTitle = "新增網址"
    static let addURLInfo = "點小廢物時就能用預設瀏覽器打開這個網址。"
    static let addURLNamePlaceholder = "名稱（可留空）"
    static let addURLPlaceholder = "網址，例如 github.com"

    // 通用按鈕
    static let ok = "好"
    static let cancel = "取消"

    // 系統資訊面板
    static let statsTitle = "系統資訊"
    static let statsMenuButton = "設定選單"
    static let statUnavailable = "無法取得"
    static let statPending = "—"
    static let statCPU = "CPU"
    static let statCPUSystem = "系統"
    static let statCPUUser = "使用者"
    static let statCPUIdle = "閒置"
    static let statGPU = "GPU"
    static let statGPUIntegrated = "內顯"
    static let statGPUDiscrete = "獨顯"
    static let statGPUName = "型號"
    static func statGPUCores(_ name: String, _ n: Int) -> String { "\(name)（\(n) 核心）" }
    static let statGPUMemory = "使用中的記憶體"
    static let statGPUAsleep = "休眠中"
    static let statMemory = "記憶體"
    static let statMemoryPressure = "壓力"
    static let statMemoryApp = "App 記憶體"
    static let statMemoryWired = "系統核心記憶體"
    static let statMemoryCompressed = "已壓縮"
    static let statDisk = "儲存空間"
    static let statDiskUsed = "已用 / 總容量"
    static let statBattery = "電池"
    static let statBatteryNone = "未安裝"
    static let statBatteryState = "狀態"
    static let statBatteryCharging = "充電中"
    static let statBatteryDraining = "使用電池"
    static let statBatteryPlugged = "已接電源"
    static let statTemperature = "溫度"
    static let statTemperatureCPU = "CPU"
    static let statFanLeft = "左風扇"
    static let statFanRight = "右風扇"
    static func statFanAverage(_ celsius: Double) -> String { "風扇平均 \(StatFormat.temperature(celsius))" }
    static let statTemperatureUnsupported = "此機型不支援"
    static let statNetwork = "網路"
    static let statNetworkNone = "未連線"
    static let statNetworkWiFi = "Wi-Fi"
    static let statNetworkEthernet = "乙太網路"
    static let statNetworkVPN = "VPN"
    static let statNetworkOther = "其他連線"
    static let statNetworkIP = "本地 IP"
    static let statNetworkUp = "上傳"
    static let statNetworkDown = "下載"

    // 登入時自動啟動
    static let loginItemApproval = "還需要你在系統設定允許"
    static let loginItemApprovalInfo = "按「好」後會打開「登入項目與延伸功能」，請把 DeskOcto 打開。"

    // 錯誤訊息
    static let errLoginItem = "無法變更「登入時自動啟動」"
    static func errLoginItemInfo(_ reason: String) -> String {
        "請確認 DeskOcto 放在「應用程式」資料夾後再試一次。\n系統訊息：\(reason)"
    }
    static let errInvalidURL = "網址格式不正確"
    static let errInvalidURLInfo = "請輸入像 https://github.com 這樣的網址。"
    static func errAppNotFound(_ name: String) -> String { "找不到「\(name)」" }
    static let errAppNotFoundInfo = "這個 App 可能已經被移動或刪除，請從選單列移除後重新加入。"
    static func errOpenFailed(_ name: String) -> String { "無法開啟「\(name)」" }
    static let errConfigBroken = "設定檔格式有誤，無法讀取"
    static let errConfigBrokenInfo = "請檢查 launchers.json 的內容；修好後選「重新載入設定檔」。"
    static let errSaveFailed = "設定檔存檔失敗"
    static let errRoastsBroken = "嘲諷詞庫格式有誤，無法讀取"
    static let errRoastsBrokenInfo = "roasts.json 應該是「情境」對應「一串句子」，例如 {\"通用\": [\"第一句\", \"第二句\"]}；修好後選「重新載入設定檔」。"
    static let errQuotesBroken = "台詞檔格式有誤，無法讀取"
    static let errQuotesBrokenInfo = "quotes.json 應該是一個字串陣列，例如 [\"第一句\", \"第二句\"]；修好後選「重新載入設定檔」。"
}
