import AppKit

struct LaunchItem: Codable, Equatable {
    enum Kind: String, Codable { case app, url }
    var kind: Kind
    var name: String
    var target: String      // app：.app 的完整路徑；url：網址
}

/// 讀寫 ~/Library/Application Support/DeskOcto/launchers.json
final class LauncherStore {
    private(set) var items: [LaunchItem] = []
    let fileURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        fileURL = base.appendingPathComponent("DeskOcto", isDirectory: true)
            .appendingPathComponent("launchers.json")
    }

    /// 回傳 false 代表檔案存在但格式有誤。
    @discardableResult
    func load() -> Bool {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            items = Self.defaults()
            save()
            return true
        }
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([LaunchItem].self, from: data) else {
            return false
        }
        items = decoded
        return true
    }

    func add(_ item: LaunchItem) { items.append(item); save() }
    func remove(at index: Int) {
        guard items.indices.contains(index) else { return }
        items.remove(at: index); save()
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
            try enc.encode(items).write(to: fileURL, options: .atomic)
        } catch {
            Alerts.show(Strings.errSaveFailed, info: error.localizedDescription)
        }
    }

    private static func defaults() -> [LaunchItem] {
        var list: [LaunchItem] = []
        for path in ["/System/Applications/Utilities/Terminal.app", "/System/Applications/Notes.app"]
        where FileManager.default.fileExists(atPath: path) {
            list.append(LaunchItem(kind: .app, name: Launcher.appName(atPath: path), target: path))
        }
        list.append(LaunchItem(kind: .url, name: "Google", target: "https://www.google.com"))
        return list
    }
}

enum Launcher {
    static func appName(atPath path: String) -> String {
        let name = FileManager.default.displayName(atPath: path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    static func open(_ item: LaunchItem) {
        switch item.kind {
        case .app:
            guard FileManager.default.fileExists(atPath: item.target) else {
                Alerts.show(Strings.errAppNotFound(item.name), info: Strings.errAppNotFoundInfo)
                return
            }
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: item.target),
                                               configuration: NSWorkspace.OpenConfiguration()) { _, error in
                if let error {
                    DispatchQueue.main.async {
                        Alerts.show(Strings.errOpenFailed(item.name), info: error.localizedDescription)
                    }
                }
            }
        case .url:
            guard let url = normalizedURL(item.target) else {
                Alerts.show(Strings.errInvalidURL, info: Strings.errInvalidURLInfo)
                return
            }
            NSWorkspace.shared.open(url)
        }
    }

    /// 補上 https://，並確認有主機名稱。
    static func normalizedURL(_ raw: String) -> URL? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.contains("://") { s = "https://" + s }
        guard let url = URL(string: s), let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    static func icon(for item: LaunchItem) -> NSImage {
        switch item.kind {
        case .app:
            return NSWorkspace.shared.icon(forFile: item.target)
        case .url:
            if let url = normalizedURL(item.target),
               let browser = NSWorkspace.shared.urlForApplication(toOpen: url) {
                return NSWorkspace.shared.icon(forFile: browser.path)
            }
            return NSImage(systemSymbolName: "globe", accessibilityDescription: nil) ?? NSImage()
        }
    }
}

enum Alerts {
    static func show(_ message: String, info: String = "") {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = info
        alert.addButton(withTitle: Strings.ok)
        alert.runModal()
    }
}
