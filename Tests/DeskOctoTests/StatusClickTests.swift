import AppKit
import Testing
@testable import DeskOcto

@Suite struct StatusClickTests {
    @Test("1.1 左鍵開面板") func leftClick() {
        #expect(StatusClick(type: .leftMouseUp, modifiers: []) == .panel)
        #expect(StatusClick(type: .leftMouseUp, modifiers: .shift) == .panel)
    }

    @Test("7.2 右鍵，或按住 Control 再點，開設定選單") func menuClick() {
        #expect(StatusClick(type: .rightMouseUp, modifiers: []) == .menu)
        #expect(StatusClick(type: .leftMouseUp, modifiers: .control) == .menu)
    }

    @Test("輔助使用等沒有滑鼠事件的觸發方式，開面板") func noEvent() {
        #expect(StatusClick(type: nil, modifiers: []) == .panel)
    }
}
