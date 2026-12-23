import Foundation

/// 使用者可以自己改的台詞檔，存在 ~/Library/Application Support/DeskOcto/。
struct LineFile<Content: Codable> {
    let url: URL

    init(name: String) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        url = base.appendingPathComponent("DeskOcto", isDirectory: true).appendingPathComponent(name)
    }

    var exists: Bool { FileManager.default.fileExists(atPath: url.path) }

    /// 檔案不存在就用預設內容建立一份；回傳 nil 代表檔案存在但格式有誤。
    func load(defaults: Content) -> Content? {
        guard exists else {
            save(defaults)
            return defaults
        }
        return (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Content.self, from: $0) }
    }

    @discardableResult
    func save(_ content: Content) -> Bool {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes, .sortedKeys]
            try enc.encode(content).write(to: url, options: .atomic)
            return true
        } catch {
            Alerts.show(Strings.errSaveFailed, info: error.localizedDescription)
            return false
        }
    }
}

extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
