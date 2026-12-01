import AppKit
import ServiceManagement

final class AppHolder {
    static let controller = SumikaController()
}

@main
enum Main {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let controller = AppHolder.controller
        app.delegate = controller
        app.run()
    }
}

final class SumikaController: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    var items: [DesktopItem] = []
    private(set) var displays: [DisplaySnapshot] = []
    private(set) var statuses: [UUID: ItemRuntimeStatus] = [:]
    private(set) var editing = false

    private let store = ItemStore(fileURL: SupportPaths.items)
    private let instanceLock = InstanceLock()
    private var allowsSave = true
    private var windows: [UUID: ItemWindowController] = [:]
    private var settingsWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private var editMenuItem: NSMenuItem?
    private var loginMenuItem: NSMenuItem?
    private var screenObserver: NSObjectProtocol?
    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var keepAlive: NSObjectProtocol?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let lockURL = SupportPaths.directory.appendingPathComponent("instance.lock")
        guard instanceLock.acquire(at: lockURL) else {
            DistributedNotificationCenter.default().postNotificationName(
                .sumikaOpenSettings,
                object: nil,
                userInfo: nil,
                deliverImmediately: true
            )
            NSApp.terminate(nil)
            return
        }
        DistributedNotificationCenter.default().addObserver(
            forName: .sumikaOpenSettings,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.openSettings(nil)
        }
        do {
            let loaded = try store.loadOrCreate()
            items = loaded.items
            if let notice = loaded.notice {
                presentMessage("設定ファイルを読めませんでした", notice)
            }
        } catch {
            allowsSave = false
            presentMessage("設定ファイルを読めませんでした", "元のファイルはそのまま残しています。\(error.localizedDescription)")
        }
        installMainMenu()
        makeStatusItem()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.syncWindows()
        }
        keepAlive = ProcessInfo.processInfo.beginActivity(
            options: [.suddenTerminationDisabled, .automaticTerminationDisabled],
            reason: "デスクトップに表示している"
        )
        let workspace = NSWorkspace.shared.notificationCenter
        sleepObserver = workspace.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.windows.values.forEach { $0.prepareForSleep() }
        }
        wakeObserver = workspace.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.windows.values.forEach { $0.refreshNow() }
        }
        syncWindows()
    }

    func applicationWillTerminate(_ notification: Notification) {
        windows.values.forEach { $0.close() }
    }

    func update(_ id: UUID, _ mutate: (inout DesktopItem) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        mutate(&items[index])
        save()
        syncWindows()
    }

    @discardableResult
    func add(kind: ItemKind) -> UUID {
        let display = displays.first
        let placement = Placement(
            displayUUID: display?.uuid ?? "pending:0",
            displayName: display?.name ?? "ディスプレイ",
            legacyDisplayID: nil,
            anchor: .center,
            offsetX: 0,
            offsetY: 0,
            width: kind == .localHTML ? 640 : 280,
            height: kind == .localHTML ? 300 : (kind == .commandHTML ? 160 : 120)
        )
        let order = (items.map(\.order).max() ?? -1) + 1
        let item: DesktopItem
        switch kind {
        case .command:
            item = DesktopItem(
                id: UUID(),
                name: "コマンド",
                enabled: true,
                order: order,
                kind: kind,
                placement: placement,
                refreshInterval: 60,
                command: "date '+%H:%M:%S'",
                fontName: "LucidaGrande",
                fontSize: 24,
                textColorHex: "#FFFFFF",
                textAlignment: .left
            )
        case .commandHTML:
            item = DesktopItem(
                id: UUID(),
                name: "HTMLコマンド",
                enabled: true,
                order: order,
                kind: kind,
                placement: placement,
                refreshInterval: 60,
                command: ""
            )
        case .localHTML:
            item = DesktopItem(
                id: UUID(),
                name: "HTML",
                enabled: true,
                order: order,
                kind: kind,
                placement: placement,
                refreshInterval: 60,
                htmlPath: "",
                zoom: 1
            )
        case .svgURL:
            item = DesktopItem(
                id: UUID(),
                name: "SVG",
                enabled: true,
                order: order,
                kind: kind,
                placement: placement,
                remoteURL: "https://",
                zoom: 1
            )
        }
        items.append(item)
        save()
        syncWindows()
        settingsView?.noteModelChanged()
        openSettings(selecting: item.id)
        return item.id
    }

    func delete(_ id: UUID) {
        items.removeAll { $0.id == id }
        windows[id]?.close()
        windows[id] = nil
        statuses[id] = nil
        save()
        writeStatuses()
        syncWindows()
        settingsView?.noteModelChanged()
    }

    func displayLabel(for item: DesktopItem) -> String {
        let connected = displays.contains {
            $0.uuid.compare(item.placement.displayUUID, options: .caseInsensitive) == .orderedSame
        }
        if connected {
            return item.placement.displayName
        }
        return "未接続: \(item.placement.displayName)"
    }

    func setEditing(_ enabled: Bool) {
        editing = enabled
        for window in windows.values {
            window.setEditing(enabled)
        }
        settingsView?.noteModelChanged()
    }

    func syncWindows() {
        displays = DisplayCatalog.current()
        let result = DisplayLayout.layout(items: items, displays: displays)
        if result.items != items {
            items = result.items
            save()
        }
        let ids = Set(items.map(\.id))
        for id in windows.keys where !ids.contains(id) {
            windows[id]?.close()
            windows[id] = nil
        }
        for item in items.sorted(by: { $0.order < $1.order }) {
            let controller = windows[item.id] ?? makeWindow(for: item)
            windows[item.id] = controller
            controller.setEditing(editing)
            controller.apply(item: item, frame: result.frames[item.id])
        }
        settingsView?.noteModelChanged()
    }

    private func makeWindow(for item: DesktopItem) -> ItemWindowController {
        let controller = ItemWindowController(item: item)
        controller.onStatus = { [weak self] status in
            self?.statuses[status.id] = status
            self?.writeStatuses()
            self?.settingsView?.refreshStatus()
        }
        controller.onFrameCommit = { [weak self] frame in
            self?.commit(frame, for: item.id)
        }
        return controller
    }

    private func commit(_ frame: NSRect, for id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let rect = DisplayRect(frame)
        let center = DisplayPoint(x: rect.midX, y: rect.midY)
        let current = displays.first {
            $0.uuid.compare(items[index].placement.displayUUID, options: .caseInsensitive) == .orderedSame
        }
        let display = displays.first { $0.frame.contains(center) } ?? current
        guard let display else { return }
        let anchor = items[index].placement.anchor
        items[index].placement = PlacementMath.placement(
            fitting: rect,
            anchor: anchor,
            on: display.frame,
            displayUUID: display.uuid,
            displayName: display.name
        )
        save()
        syncWindows()
    }

    private func save() {
        guard allowsSave else { return }
        do {
            try store.save(items)
        } catch {
            presentError(error)
        }
    }

    private func statusImage() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            let card = NSBezierPath(roundedRect: NSRect(x: 1, y: 4, width: 16, height: 10), xRadius: 2, yRadius: 2)
            NSColor(srgbRed: 0.953, green: 0.933, blue: 0.902, alpha: 1).setFill()
            card.fill()
            NSColor(srgbRed: 0.35, green: 0.32, blue: 0.28, alpha: 1).setStroke()
            card.lineWidth = 0.8
            card.stroke()
            let dot = NSBezierPath(ovalIn: NSRect(x: 3, y: 7.4, width: 4.4, height: 4.4))
            NSColor(srgbRed: 0.878, green: 0.478, blue: 0.239, alpha: 1).setFill()
            dot.fill()
            return true
        }
        image.isTemplate = false
        image.accessibilityDescription = "Sumika"
        return image
    }

    private func writeStatuses() {
        StatusFile.write(items.compactMap { statuses[$0.id] })
    }

    private func makeStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = statusImage()
            button.toolTip = "Sumika"
        }
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(menuItem("今すぐ更新", #selector(refreshAll(_:))))
        menu.addItem(.separator())
        menu.addItem(menuItem("設定…", #selector(openSettings(_:))))
        editMenuItem = menuItem("配置を編集", #selector(toggleEditing(_:)))
        menu.addItem(editMenuItem!)
        menu.addItem(.separator())
        loginMenuItem = menuItem("ログイン時に開く", #selector(toggleLogin(_:)))
        menu.addItem(loginMenuItem!)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        menu.addItem(quit)
        item.menu = menu
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        editMenuItem?.state = editing ? .on : .off
        switch SMAppService.mainApp.status {
        case .enabled:
            loginMenuItem?.state = .on
            loginMenuItem?.title = "ログイン時に開く"
        case .requiresApproval:
            loginMenuItem?.state = .mixed
            loginMenuItem?.title = "ログイン時に開く (システム設定での承認が必要)"
        default:
            loginMenuItem?.state = .off
            loginMenuItem?.title = "ログイン時に開く"
        }
    }

    @objc func openSettings(_ sender: Any?) {
        openSettings(selecting: items.sorted { $0.order < $1.order }.first?.id)
    }

    @objc func refreshAll(_ sender: Any?) {
        windows.values.forEach { $0.refreshNow() }
    }

    @objc func addCommand(_ sender: Any?) { _ = add(kind: .command) }
    @objc func addHTML(_ sender: Any?) { _ = add(kind: .localHTML) }
    @objc func addCommandHTML(_ sender: Any?) { _ = add(kind: .commandHTML) }
    @objc func addSVG(_ sender: Any?) { _ = add(kind: .svgURL) }

    @objc func deleteSelectedItem(_ sender: Any?) {
        guard let id = settingsView?.selectedItemID, let item = items.first(where: { $0.id == id }) else { return }
        let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let alert = NSAlert()
        alert.messageText = name.isEmpty ? "この項目を削除しますか？" : "「\(name)」を削除しますか？"
        alert.informativeText = "デスクトップ上の表示も消えます。"
        alert.addButton(withTitle: "削除")
        alert.addButton(withTitle: "キャンセル")
        alert.alertStyle = .warning
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        delete(id)
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(deleteSelectedItem(_:)):
            return settingsView?.selectedItemID != nil
        case #selector(toggleEditing(_:)):
            item.state = editing ? .on : .off
            return true
        default:
            return true
        }
    }

    private func openSettings(selecting id: UUID?) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        let created = settingsWindow == nil
        if created {
            let controller = SettingsViewController(model: self)
            let window = NSWindow(contentViewController: controller)
            window.title = "設定"
            window.setContentSize(NSSize(width: 780, height: 520))
            window.minSize = NSSize(width: 680, height: 420)
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.titlebarAppearsTransparent = false
            window.toolbarStyle = .unified
            window.isReleasedWhenClosed = false
            window.delegate = self
            controller.installToolbar(on: window)
            settingsWindow = window
            window.center()
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        if let id {
            settingsView?.select(id)
        }
    }

    private func menuItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private var settingsView: SettingsViewController? {
        settingsWindow?.contentViewController as? SettingsViewController
    }

    @objc func toggleEditing(_ sender: Any?) {
        setEditing(!editing)
    }

    @objc func toggleLogin(_ sender: Any?) {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            presentError(error)
        }
    }

    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === settingsWindow {
            settingsWindow = nil
            DispatchQueue.main.async { [weak self] in
                self?.returnToMenuBarIfIdle()
            }
        }
    }

    private func returnToMenuBarIfIdle() {
        let hasSettings = settingsWindow?.isVisible == true
        if !hasSettings {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}
