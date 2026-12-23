import AppKit

/// 在選單列圖示上的點擊要打開什麼。
enum StatusClick {
    case panel, menu

    init(type: NSEvent.EventType?, modifiers: NSEvent.ModifierFlags) {
        self = type == .rightMouseUp || modifiers.contains(.control) ? .menu : .panel
    }
}

/// 選單列的小廢物圖示：左鍵開系統資訊面板，右鍵開設定選單。
final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let controller: PetController
    private let store: LauncherStore
    private let chatter: Chatter
    private let menu = NSMenu()
    private let panel = StatsPanel()
    private let monitor = SystemMonitor()
    private let animator: LoadAnimator

    init(controller: PetController, store: LauncherStore, chatter: Chatter) {
        self.controller = controller
        self.store = store
        self.chatter = chatter
        animator = LoadAnimator(species: controller.species, style: Settings.iconStyle)
        super.init()
        menu.delegate = self
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        animator.onFrame = { [weak self] in self?.item.button?.image = $0 }
        updateSpecies()
        updateAnimation()
        // 使用者在系統設定切換「減少動態效果」時馬上套用，不必重新啟動
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(updateAnimation),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        panel.onMenu = { [weak self] in self?.showMenuFromPanel() }
        panel.onVisibilityChange = { [weak self] in self?.monitor.isDetailed = $0 }
        monitor.onUpdate = { [weak self] s in
            self?.panel.update(s)
            if case .value(let cpu) = s.cpu {
                self?.animator.load = cpu.total
                self?.chatter.updateCPU(cpu.total)
            }
        }
        monitor.start()
        // 選了選單項目就先收起面板，免得擋住接著跳出的視窗
        NotificationCenter.default.addObserver(self, selector: #selector(menuItemChosen),
                                               name: NSMenu.willSendActionNotification, object: nil)
        controller.onRequestAddApp = { [weak self] in self?.addApp() }
        controller.onSpeciesChange = { [weak self] in self?.updateSpecies() }
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        switch StatusClick(type: event?.type, modifiers: event?.modifierFlags ?? []) {
        case .menu:
            panel.close()
            // 暫時掛上選單再點一下，位置和外觀就和一般選單列選單相同
            item.menu = menu
            item.button?.performClick(nil)
            item.menu = nil
        case .panel:
            guard let button = item.button else { return }
            if panel.isShown { panel.close() } else { panel.show(from: button) }
        }
    }

    /// 漢堡按鈕：在滑鼠的位置打開同一份設定選單。
    private func showMenuFromPanel() { menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil) }

    @objc private func menuItemChosen() { if panel.isShown { panel.close() } }

    @objc private func updateAnimation() {
        animator.setRunning(LoadAnimator.shouldRun(enabled: Settings.loadAnimationEnabled,
                                                   reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion))
    }

    /// 換寵物時，圖示動畫和面板顏色一起換。
    private func updateSpecies() {
        let species = controller.species
        animator.setSpecies(species)
        // 面板裡的寵物固定用彩色，不受圖示樣式影響
        panel.setPet(IconFrames(species: species).still, accent: PanelAccent(palette: species.palette))
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(entry(Strings.menuBringBack, #selector(bringBack)))
        menu.addItem(entry(Strings.menuHide, #selector(hide)))
        menu.addItem(entry(Strings.menuSayNow, #selector(sayNow)))
        menu.addItem(entry(Strings.menuToday, #selector(sayToday)))
        let chat = entry(Strings.menuChatter, #selector(toggleChatter))
        chat.state = Settings.chatterEnabled ? .on : .off
        menu.addItem(chat)
        let freqMenu = NSMenu()
        for (i, f) in ChatFrequency.allCases.enumerated() {
            let m = entry(f.name, #selector(pickChatFrequency(_:)))
            m.tag = i
            m.state = f == Settings.chatFrequency ? .on : .off
            freqMenu.addItem(m)
        }
        let freq = NSMenuItem(title: Strings.menuChatFrequency, action: nil, keyEquivalent: "")
        freq.submenu = freqMenu
        menu.addItem(freq)
        let roast = entry(Strings.menuRoast, #selector(toggleRoast))
        roast.state = Settings.roastEnabled ? .on : .off
        menu.addItem(roast)
        let rem = entry(Strings.menuReminders, #selector(toggleReminders))
        rem.state = Settings.remindersEnabled && chatter.calendar.isAuthorized ? .on : .off
        menu.addItem(rem)
        let anim = entry(Strings.menuLoadAnimation, #selector(toggleLoadAnimation))
        anim.state = Settings.loadAnimationEnabled ? .on : .off
        menu.addItem(anim)
        let login = entry(Strings.menuLoginItem, #selector(toggleLoginItem))
        login.state = LoginItem.isEnabled ? .on : .off
        menu.addItem(login)
        let styleMenu = NSMenu()
        for (i, style) in IconStyle.allCases.enumerated() {
            let m = entry(style.name, #selector(pickIconStyle(_:)))
            m.tag = i
            m.state = style == Settings.iconStyle ? .on : .off
            styleMenu.addItem(m)
        }
        let iconStyle = NSMenuItem(title: Strings.menuIconStyle, action: nil, keyEquivalent: "")
        iconStyle.submenu = styleMenu
        menu.addItem(iconStyle)
        let count = NSMenuItem(title: Strings.menuFoundCount(controller.foundCount), action: nil, keyEquivalent: "")
        count.isEnabled = false
        menu.addItem(count)

        let petMenu = NSMenu()
        for (i, sp) in Pets.all.enumerated() {
            let m = entry(sp.name, #selector(pickPet(_:)))
            m.tag = i
            m.state = sp.id == controller.species.id ? .on : .off
            petMenu.addItem(m)
        }
        let pet = NSMenuItem(title: Strings.menuPet, action: nil, keyEquivalent: "")
        pet.submenu = petMenu
        menu.addItem(pet)

        let sizeMenu = NSMenu()
        for (i, opt) in Settings.scales.enumerated() {
            let m = entry(opt.name, #selector(pickSize(_:)))
            m.tag = i
            m.state = opt.value == controller.scale ? .on : .off
            sizeMenu.addItem(m)
        }
        let sz = NSMenuItem(title: Strings.menuSize, action: nil, keyEquivalent: "")
        sz.submenu = sizeMenu
        menu.addItem(sz)
        menu.addItem(.separator())

        let header = NSMenuItem(title: Strings.menuLaunchersHeader, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        if store.items.isEmpty {
            let none = NSMenuItem(title: Strings.menuNoLaunchers, action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
        let removeMenu = NSMenu()
        for (i, it) in store.items.enumerated() {
            let open = entry(it.name, #selector(openItem(_:)))
            open.tag = i
            let icon = Launcher.icon(for: it).copy() as! NSImage
            icon.size = NSSize(width: 16, height: 16)
            open.image = icon
            menu.addItem(open)
            let rm = entry(it.name, #selector(removeItem(_:)))
            rm.tag = i
            removeMenu.addItem(rm)
        }
        menu.addItem(entry(Strings.menuAddApp, #selector(addApp)))
        menu.addItem(entry(Strings.menuAddURL, #selector(addURL)))
        if !store.items.isEmpty {
            let rm = NSMenuItem(title: Strings.menuRemove, action: nil, keyEquivalent: "")
            rm.submenu = removeMenu
            menu.addItem(rm)
        }
        menu.addItem(.separator())
        menu.addItem(entry(Strings.menuOpenConfig, #selector(openConfig)))
        menu.addItem(entry(Strings.menuOpenQuotes, #selector(openQuotes)))
        menu.addItem(entry(Strings.menuOpenRoasts, #selector(openRoasts)))
        menu.addItem(entry(Strings.menuReloadConfig, #selector(reloadConfig)))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: Strings.menuQuit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func entry(_ title: String, _ action: Selector) -> NSMenuItem {
        let m = NSMenuItem(title: title, action: action, keyEquivalent: "")
        m.target = self
        return m
    }

    @objc private func pickPet(_ sender: NSMenuItem) { controller.setSpecies(Pets.all[sender.tag]) }
    @objc private func pickSize(_ sender: NSMenuItem) { controller.setScale(Settings.scales[sender.tag].value) }

    @objc private func sayNow() { chatter.sayNow() }
    @objc private func sayToday() { chatter.sayToday() }
    @objc private func toggleChatter() { Settings.chatterEnabled.toggle() }
    @objc private func pickChatFrequency(_ sender: NSMenuItem) {
        chatter.setFrequency(ChatFrequency.allCases[sender.tag])
    }
    @objc private func toggleReminders() {
        let turnOn = !(Settings.remindersEnabled && chatter.calendar.isAuthorized)
        chatter.setRemindersEnabled(turnOn)
    }
    @objc private func toggleRoast() { chatter.setRoastEnabled(!Settings.roastEnabled) }
    @objc private func openRoasts() { openInTextEdit(chatter.roasts.fileURL) }
    @objc private func openQuotes() { openInTextEdit(chatter.quotes.fileURL) }

    @objc private func bringBack() { controller.bringBack() }
    @objc private func hide() { controller.hideNow() }

    @objc private func openItem(_ sender: NSMenuItem) {
        guard store.items.indices.contains(sender.tag) else { return }
        Launcher.open(store.items[sender.tag])
    }

    @objc private func removeItem(_ sender: NSMenuItem) { store.remove(at: sender.tag) }

    @objc func addApp() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = Strings.addAppPrompt
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            store.add(LaunchItem(kind: .app, name: Launcher.appName(atPath: url.path), target: url.path))
        }
    }

    @objc private func addURL() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = Strings.addURLTitle
        alert.informativeText = Strings.addURLInfo
        let name = NSTextField(frame: NSRect(x: 0, y: 30, width: 280, height: 24))
        name.placeholderString = Strings.addURLNamePlaceholder
        let url = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        url.placeholderString = Strings.addURLPlaceholder
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 54))
        box.addSubview(name)
        box.addSubview(url)
        alert.accessoryView = box
        alert.addButton(withTitle: Strings.ok)
        alert.addButton(withTitle: Strings.cancel)
        alert.window.initialFirstResponder = url
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        guard let u = Launcher.normalizedURL(url.stringValue), let host = u.host else {
            Alerts.show(Strings.errInvalidURL, info: Strings.errInvalidURLInfo)
            return
        }
        let n = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        store.add(LaunchItem(kind: .url, name: n.isEmpty ? host : n, target: u.absoluteString))
    }

    @objc private func toggleLoadAnimation() {
        Settings.loadAnimationEnabled.toggle()
        updateAnimation()
    }

    @objc private func toggleLoginItem() { LoginItem.toggle() }

    @objc private func pickIconStyle(_ sender: NSMenuItem) {
        Settings.iconStyle = IconStyle.allCases[sender.tag]
        animator.setStyle(Settings.iconStyle)
    }

    @objc private func openConfig() { openInTextEdit(store.fileURL) }

    private func openInTextEdit(_ file: URL) {
        let textEdit = URL(fileURLWithPath: "/System/Applications/TextEdit.app")
        NSWorkspace.shared.open([file], withApplicationAt: textEdit, configuration: NSWorkspace.OpenConfiguration())
    }

    @objc private func reloadConfig() {
        if !store.load() { Alerts.show(Strings.errConfigBroken, info: Strings.errConfigBrokenInfo) }
        chatter.reloadLines()
    }
}
