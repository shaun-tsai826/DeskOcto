import ServiceManagement
import Testing
@testable import DeskOcto

/// 只測判斷，不真的註冊，免得測試改到這台 Mac 的登入項目。
@Suite struct LoginItemTests {
    @Test("13.2～13.4 依目前狀態決定要做什麼") func actions() {
        #expect(LoginItem.action(for: .enabled) == .unregister)
        #expect(LoginItem.action(for: .notRegistered) == .register)
        #expect(LoginItem.action(for: .notFound) == .register)
        #expect(LoginItem.action(for: .requiresApproval) == .askApproval)
    }
}
