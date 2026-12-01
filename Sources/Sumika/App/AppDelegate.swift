import AppKit

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private static let openSettingsNotification = Notification.Name("app.sumika.Sumika.openSettings")

    private var model: AppModel?
    private var coordinator: DesktopCoordinator?
    private var settings: SettingsWindowController?
    private var statusItem: StatusItemController?
    private var activity: (any NSObjectProtocol)?
    private var observers: [(center: NotificationCenter, token: any NSObjectProtocol)] = []

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) {
            app.run()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if handOffToRunningInstance() {
            NSApp.terminate(nil)
            return
        }
        let model = loadModel()
        let coordinator = DesktopCoordinator(model: model)
        self.model = model
        self.coordinator = coordinator
        settings = SettingsWindowController(model: model)
        statusItem = StatusItemController(target: self) { [weak model] in model?.isEditing ?? false }
        NSApp.mainMenu = MainMenu.make(target: self)
        coordinator.start()
        observeSystem(coordinator: coordinator)
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.suddenTerminationDisabled, .automaticTerminationDisabled],
            reason: "デスクトップに項目を表示している"
        )
        Log.app.info("起動しました")
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settings?.show()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.saveNow()
        coordinator?.closeAll()
    }

    @objc func showSettings(_ sender: Any?) {
        settings?.show()
    }

    @objc func refreshAll(_ sender: Any?) {
        coordinator?.refreshAll()
    }

    @objc func toggleEditing(_ sender: Any?) {
        model?.isEditing.toggle()
    }

    @objc func addItem(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let kind = ItemKind(rawValue: raw) else { return }
        model?.addItem(kind: kind)
        settings?.show()
    }

    @objc func deleteSelectedItem(_ sender: Any?) {
        model?.requestDeletion(of: model?.selectedItemID)
    }

    @objc func toggleLoginItem(_ sender: Any?) {
        do {
            try LoginItem.toggle()
        } catch {
            Log.app.error("ログイン項目を切り替えられませんでした: \(error.localizedDescription, privacy: .public)")
            presentAlert("ログイン項目を切り替えられませんでした", error.localizedDescription)
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(deleteSelectedItem(_:)):
            return model?.selectedItemID != nil
        case #selector(toggleEditing(_:)):
            menuItem.state = model?.isEditing == true ? .on : .off
            return true
        default:
            return true
        }
    }

    private func handOffToRunningInstance() -> Bool {
        guard let bundleID = Bundle.main.bundleIdentifier else { return false }
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
        guard !others.isEmpty else {
            let token = DistributedNotificationCenter.default().addObserver(
                forName: Self.openSettingsNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.settings?.show() }
            }
            observers.append((DistributedNotificationCenter.default(), token))
            return false
        }
        DistributedNotificationCenter.default().postNotificationName(
            Self.openSettingsNotification,
            object: nil,
            userInfo: nil,
            deliverImmediately: true
        )
        return true
    }

    private func loadModel() -> AppModel {
        let store = ItemStore.standard
        do {
            let loaded = try store.loadOrCreate()
            if let notice = loaded.notice {
                Log.store.error("設定ファイルを読めず、退避しました")
                presentAlert("設定ファイルを読めませんでした", notice)
            }
            let model = AppModel(items: loaded.items, persist: store.save)
            model.onSaveError = { [weak self] error in
                self?.presentAlert("設定ファイルを保存できませんでした", error.localizedDescription)
            }
            return model
        } catch {
            Log.store.error("設定ファイルを読めませんでした: \(error.localizedDescription, privacy: .public)")
            presentAlert(
                "設定ファイルを読めませんでした",
                "元のファイルはそのまま残し、変更は保存しません。\(error.localizedDescription)"
            )
            return AppModel(items: [], persist: nil)
        }
    }

    private func observeSystem(coordinator: DesktopCoordinator) {
        observe(NotificationCenter.default, NSApplication.didChangeScreenParametersNotification) {
            coordinator.displaysChanged()
        }
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.willSleepNotification) {
            coordinator.suspend()
        }
        observe(workspace, NSWorkspace.didWakeNotification) {
            coordinator.displaysChanged()
            coordinator.resume()
        }
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, _ action: @escaping @MainActor () -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { action() }
        }
        observers.append((center, token))
    }

    private func presentAlert(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }
}
