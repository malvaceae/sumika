import AppKit

final class ItemWindowController {
    let id: UUID
    private let window: DesktopWindow
    private let root = DesktopRootView()
    private let shell = ShellContentView()
    private let commands = CommandRunner()
    private var webContent: WebContentView?
    private var item: DesktopItem
    private var timer: Timer?
    private var scheduledInterval: Double?
    private var visible = false
    private var contentKey = ""
    private var reloadWork: DispatchWorkItem?
    private var reloadCount = 0
    private var lastRefresh: Date?
    private var lastError: String?
    var onStatus: ((ItemRuntimeStatus) -> Void)?
    var onFrameCommit: ((NSRect) -> Void)?

    init(item: DesktopItem) {
        self.id = item.id
        self.item = item
        window = DesktopWindow(
            contentRect: NSRect(x: 0, y: 0, width: item.placement.width, height: item.placement.height),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = DesktopWindow.desktopLevel
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.title = item.id.uuidString
        window.contentView = root
        shell.autoresizingMask = [.width, .height]
        root.onFrameCommit = { [weak self] frame in
            self?.onFrameCommit?(frame)
        }
    }

    func setEditing(_ editing: Bool) {
        root.editing = editing
        root.itemName = item.name
        window.ignoresMouseEvents = !editing
        window.allowsKey = editing
        window.level = editing ? .floating : DesktopWindow.desktopLevel
        if !editing && visible {
            window.orderFrontRegardless()
        }
    }

    func apply(item: DesktopItem, frame: DisplayRect?) {
        self.item = item
        root.itemName = item.name
        let show = item.enabled && frame != nil
        if show, let frame {
            let rect = frame.nsRect
            if !root.isInteracting && !window.frame.equalTo(rect) {
                window.setFrame(rect, display: true)
            }
            installContent(for: item)
            if !visible {
                visible = true
                if item.kind == .command || item.kind == .commandHTML {
                    contentKey = commandContentKey(item)
                    refresh()
                }
            } else if item.kind == .command || item.kind == .commandHTML {
                scheduleCommandReloadIfNeeded()
            }
            window.orderFrontRegardless()
            ensureTimer(item.refreshInterval)
        } else if visible || window.isVisible {
            visible = false
            window.orderOut(nil)
            stopTimer()
        }
    }

    func refreshNow() {
        guard visible else { return }
        refresh()
    }

    func prepareForSleep() {
        commands.stop()
    }

    func close() {
        stopTimer()
        commands.stop()
        window.orderOut(nil)
        window.contentView = nil
    }

    private func installContent(for item: DesktopItem) {
        let content: NSView
        switch item.kind {
        case .command:
            content = shell
            shell.apply(item)
        case .commandHTML:
            content = web()
        case .localHTML, .svgURL:
            content = web()
            web().apply(item)
        }
        if content.superview !== root {
            root.subviews.forEach { $0.removeFromSuperview() }
            content.frame = root.bounds
            root.addSubview(content)
        }
    }

    private func ensureTimer(_ interval: Double?) {
        let next = RefreshInterval.normalized(interval)
        if next == scheduledInterval, (next == nil || timer != nil) {
            return
        }
        stopTimer()
        scheduledInterval = next
        guard let next else { return }
        let timer = Timer(timeInterval: next, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        scheduledInterval = nil
    }

    private func web() -> WebContentView {
        if let webContent {
            return webContent
        }
        let view = WebContentView()
        view.autoresizingMask = [.width, .height]
        view.onFinish = { [weak self] in
            self?.noteSuccess()
        }
        view.onFailure = { [weak self] message in
            self?.noteFailure(message)
        }
        webContent = view
        return view
    }

    private func commandContentKey(_ item: DesktopItem) -> String {
        "\(item.kind.rawValue)\n\(item.command ?? "")"
    }

    private func scheduleCommandReloadIfNeeded() {
        let key = commandContentKey(item)
        guard key != contentKey else { return }
        contentKey = key
        reloadWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.refresh()
        }
        reloadWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    private func refresh() {
        guard item.enabled else { return }
        switch item.kind {
        case .command, .commandHTML:
            guard let command = item.command, !command.isEmpty else {
                noteFailure("コマンドが空です")
                return
            }
            lastError = nil
            publish(running: true)
            commands.run(command) { [weak self] result in
                DispatchQueue.main.async {
                    guard let self else { return }
                    switch result {
                    case .success(let text):
                        if self.item.kind == .commandHTML {
                            self.web().showHTML(text)
                        } else {
                            self.shell.setText(text)
                            self.noteSuccess()
                        }
                    case .failure(let error):
                        self.noteFailure(error.localizedDescription)
                    }
                }
            }
        case .localHTML, .svgURL:
            lastError = nil
            publish(running: true)
            web().reload()
        }
    }

    private func noteSuccess() {
        reloadCount += 1
        lastRefresh = Date()
        lastError = nil
        publish(running: false)
    }

    private func noteFailure(_ message: String) {
        lastError = message
        publish(running: false)
    }

    private func publish(running: Bool) {
        onStatus?(ItemRuntimeStatus(
            id: item.id,
            kind: item.kind.rawValue,
            reloadCount: reloadCount,
            lastRefresh: lastRefresh,
            lastError: lastError,
            running: running
        ))
    }
}
