import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = LauncherStore()
    private var controller: PetController?
    private var statusMenu: StatusMenu?
    private var chatter: Chatter?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let ok = store.load()
        let c = PetController(store: store)
        controller = c
        let ch = Chatter(controller: c)
        chatter = ch
        statusMenu = StatusMenu(controller: c, store: store, chatter: ch)
        ch.start()
        if !ok { Alerts.show(Strings.errConfigBroken, info: Strings.errConfigBrokenInfo) }
        // 開發用：`--demo-ring` 啟動 3 秒後自動點一下寵物，方便檢查環形選單
        if CommandLine.arguments.contains("--demo-ring") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { c.handleClick() }
        }
    }
}

// 開發用：`DeskOcto --export-sprites 檔名.png` 把各種姿勢排成一張圖，方便檢查美術。
if let i = CommandLine.arguments.firstIndex(of: "--export-sprites"), i + 1 < CommandLine.arguments.count {
    SpriteSheet.export(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)   // 不出現在 Dock
app.run()
