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

    // 錯誤訊息
    static let errInvalidURL = "網址格式不正確"
    static let errInvalidURLInfo = "請輸入像 https://github.com 這樣的網址。"
    static func errAppNotFound(_ name: String) -> String { "找不到「\(name)」" }
    static let errAppNotFoundInfo = "這個 App 可能已經被移動或刪除，請從選單列移除後重新加入。"
    static func errOpenFailed(_ name: String) -> String { "無法開啟「\(name)」" }
    static let errConfigBroken = "設定檔格式有誤，無法讀取"
    static let errConfigBrokenInfo = "請檢查 launchers.json 的內容；修好後選「重新載入設定檔」。"
    static let errSaveFailed = "設定檔存檔失敗"
}
