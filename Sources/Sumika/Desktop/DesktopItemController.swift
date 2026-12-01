import AppKit

@MainActor
final class DesktopItemController {
    private static let restartDelay: Duration = .milliseconds(500)

    let id: UUID
    private let window = DesktopWindow()
    private let frameView = DesktopFrameView()
    private let textView: TextContentView?
    private let webView: WebContentView?
    private var item: DesktopItem
    private var isShown = false
    private var refreshTask: Task<Void, Never>?
    private var restartTask: Task<Void, Never>?
    private var status = ItemStatus()
    private let onStatus: (UUID, ItemStatus) -> Void

    init(item: DesktopItem, onStatus: @escaping (UUID, ItemStatus) -> Void, onFrameCommit: @escaping (UUID, DisplayRect) -> Void) {
        id = item.id
        self.item = item
        self.onStatus = onStatus
        switch item.kind {
        case .command:
            textView = TextContentView()
            webView = nil
            frameView.content = textView
        case .localHTML, .htmlCommand, .svgURL:
            textView = nil
            webView = WebContentView()
            frameView.content = webView
        }
        window.contentView = frameView
        frameView.onFrameCommit = { [id] frame in
            onFrameCommit(id, DisplayRect(frame))
        }
        webView?.onContentProcessTermination = { [weak self] in
            self?.refreshNow()
        }
    }

    func apply(_ item: DesktopItem, frame: DisplayRect?, isEditing: Bool) {
        let previous = self.item
        self.item = item
        frameView.title = item.name
        frameView.isEditing = isEditing
        window.setEditing(isEditing)
        applyStyle()
        guard item.isVisible, let frame else {
            hide()
            return
        }
        if !frameView.isTracking, !window.frame.equalTo(frame.nsRect) {
            window.setFrame(frame.nsRect, display: true)
        }
        window.orderFrontRegardless()
        if !isShown {
            isShown = true
            restartRefreshing()
        } else if previous.refreshSource != item.refreshSource {
            scheduleRestart()
        }
    }

    func refreshNow() {
        guard isShown else { return }
        restartRefreshing()
    }

    func suspend() {
        cancelRefreshing()
    }

    func resume() {
        refreshNow()
    }

    func close() {
        cancelRefreshing()
        isShown = false
        window.orderOut(nil)
        window.contentView = nil
    }

    private func hide() {
        guard isShown || window.isVisible else { return }
        isShown = false
        cancelRefreshing()
        window.orderOut(nil)
    }

    private func applyStyle() {
        if case .command(let content) = item.content {
            textView?.apply(content)
        }
        if let zoom = item.content.zoom {
            webView?.zoom = zoom
        }
    }

    private func scheduleRestart() {
        restartTask?.cancel()
        restartTask = Task { [weak self] in
            do {
                try await Task.sleep(for: Self.restartDelay)
            } catch {
                return
            }
            self?.restartRefreshing()
        }
    }

    private func cancelRefreshing() {
        restartTask?.cancel()
        restartTask = nil
        refreshTask?.cancel()
        refreshTask = nil
        webView?.cancelLoading()
        if status.isRunning {
            status.isRunning = false
            onStatus(id, status)
        }
    }

    private func restartRefreshing() {
        cancelRefreshing()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.refreshOnce()
                guard let interval = self.item.effectiveRefreshInterval else { return }
                do {
                    try await Task.sleep(for: .seconds(interval))
                } catch {
                    return
                }
            }
        }
    }

    private func refreshOnce() async {
        status.isRunning = true
        onStatus(id, status)
        do {
            try await load(item.content)
            status.lastSuccess = .now
            status.lastError = nil
        } catch is CancellationError {
            return
        } catch {
            status.lastError = error.localizedDescription
            Log.items.error("項目\(self.id.uuidString, privacy: .public)の更新に失敗しました: \(error.localizedDescription, privacy: .private)")
        }
        status.isRunning = false
        onStatus(id, status)
    }

    private func load(_ content: ItemContent) async throws {
        switch content {
        case .command(let content):
            let text = try await CommandRunner.run(try Self.nonEmpty(content.command))
            try Task.checkCancellation()
            textView?.text = text
        case .htmlCommand(let content):
            let html = try await CommandRunner.run(try Self.nonEmpty(content.command))
            try await webView?.load(.html(html))
        case .localHTML(let content):
            try await webView?.load(.file(try content.fileURL()))
        case .svgURL(let content):
            try await webView?.load(.remote(try content.webURL()))
        }
    }

    private static func nonEmpty(_ command: String) throws -> String {
        guard !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ItemContentError.emptyCommand
        }
        return command
    }
}
