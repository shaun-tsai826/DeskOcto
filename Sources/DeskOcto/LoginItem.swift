import ServiceManagement

/// 「登入時自動啟動」。狀態由 macOS 保管，使用者在系統設定改了也會同步，所以不另外存。
enum LoginItem {
    enum Action { case register, unregister, askApproval }

    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func action(for status: SMAppService.Status) -> Action {
        switch status {
        case .enabled: return .unregister
        case .requiresApproval: return .askApproval     // 使用者曾在系統設定關掉，只能到那裡打開
        default: return .register                       // 第一次使用時是 notFound，不是錯誤
        }
    }

    static func toggle() {
        let service = SMAppService.mainApp
        do {
            switch action(for: service.status) {
            case .unregister: try service.unregister()
            case .askApproval: askApproval()
            case .register:
                try service.register()
                if service.status == .requiresApproval { askApproval() }
            }
        } catch {
            Alerts.show(Strings.errLoginItem, info: Strings.errLoginItemInfo(error.localizedDescription))
        }
    }

    private static func askApproval() {
        Alerts.show(Strings.loginItemApproval, info: Strings.loginItemApprovalInfo)
        SMAppService.openSystemSettingsLoginItems()
    }
}
