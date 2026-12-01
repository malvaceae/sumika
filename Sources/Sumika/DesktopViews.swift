import AppKit
import WebKit

final class DesktopWindow: NSWindow {
    var allowsKey = false

    override var canBecomeKey: Bool { allowsKey }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    static let desktopLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 5)
}

final class DesktopRootView: NSView {
    var editing = false {
        didSet { needsDisplay = true }
    }
    var itemName = ""
    private(set) var isInteracting = false
    var onFrameCommit: ((NSRect) -> Void)?
    private var tracking: NSTrackingArea?

    override var isOpaque: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard editing, bounds.contains(point) else { return nil }
        return self
    }

    override func draw(_ dirtyRect: NSRect) {
        guard editing else { return }
        NSColor.white.setStroke()
        let path = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1))
        path.lineWidth = 2
        path.stroke()
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11),
            .foregroundColor: NSColor.white,
        ]
        itemName.draw(at: NSPoint(x: 6, y: bounds.height - 18), withAttributes: attributes)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking {
            removeTrackingArea(tracking)
        }
        let area = NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseMoved(with event: NSEvent) {
        guard editing else { return }
        cursor(for: edge(at: convert(event.locationInWindow, from: nil))).set()
    }

    override func mouseDown(with event: NSEvent) {
        guard editing, let window else { return }
        let edge = edge(at: convert(event.locationInWindow, from: nil))
        isInteracting = true
        let startFrame = window.frame
        let startMouse = NSEvent.mouseLocation
        window.trackEvents(matching: [.leftMouseDragged, .leftMouseUp], timeout: .infinity, mode: .eventTracking) { event, stop in
            guard let event else { return }
            let mouse = NSEvent.mouseLocation
            self.resize(edge: edge, startFrame: startFrame, dx: mouse.x - startMouse.x, dy: mouse.y - startMouse.y)
            if event.type == .leftMouseUp {
                stop.pointee = true
                self.isInteracting = false
                self.onFrameCommit?(window.frame)
            }
        }
    }

    private func resize(edge: Edge, startFrame: NSRect, dx: CGFloat, dy: CGFloat) {
        guard let window else { return }
        var frame = startFrame
        switch edge {
        case .move:
            frame.origin.x += dx
            frame.origin.y += dy
        case .left:
            frame.origin.x += dx
            frame.size.width -= dx
        case .right:
            frame.size.width += dx
        case .bottom:
            frame.origin.y += dy
            frame.size.height -= dy
        case .top:
            frame.size.height += dy
        case .topLeft:
            frame.origin.x += dx
            frame.size.width -= dx
            frame.size.height += dy
        case .topRight:
            frame.size.width += dx
            frame.size.height += dy
        case .bottomLeft:
            frame.origin.x += dx
            frame.origin.y += dy
            frame.size.width -= dx
            frame.size.height -= dy
        case .bottomRight:
            frame.origin.y += dy
            frame.size.width += dx
            frame.size.height -= dy
        }
        let minimum: CGFloat = 40
        if frame.size.width < minimum {
            if edge == .left || edge == .topLeft || edge == .bottomLeft {
                frame.origin.x -= minimum - frame.size.width
            }
            frame.size.width = minimum
        }
        if frame.size.height < minimum {
            if edge == .bottom || edge == .bottomLeft || edge == .bottomRight {
                frame.origin.y -= minimum - frame.size.height
            }
            frame.size.height = minimum
        }
        window.setFrame(frame, display: true)
    }

    private enum Edge {
        case move, left, right, bottom, top, topLeft, topRight, bottomLeft, bottomRight
    }

    private func edge(at point: NSPoint) -> Edge {
        let margin: CGFloat = 8
        let left = point.x <= margin
        let right = point.x >= bounds.width - margin
        let bottom = point.y <= margin
        let top = point.y >= bounds.height - margin
        switch (left, right, bottom, top) {
        case (true, _, true, _): return .bottomLeft
        case (_, true, true, _): return .bottomRight
        case (true, _, _, true): return .topLeft
        case (_, true, _, true): return .topRight
        case (true, _, _, _): return .left
        case (_, true, _, _): return .right
        case (_, _, true, _): return .bottom
        case (_, _, _, true): return .top
        default: return .move
        }
    }

    private func cursor(for edge: Edge) -> NSCursor {
        switch edge {
        case .left, .right: return .resizeLeftRight
        case .bottom, .top: return .resizeUpDown
        case .bottomLeft, .topRight: return .crosshair
        case .topLeft, .bottomRight: return .crosshair
        case .move: return .openHand
        }
    }
}

final class ShellContentView: NSView {
    private let textView = NSTextView()

    override var isOpaque: Bool { false }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        textView.isEditable = false
        textView.isSelectable = false
        textView.drawsBackground = false
        textView.backgroundColor = .clear
        textView.isRichText = false
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.frame = bounds
        autoresizesSubviews = true
        addSubview(textView)
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        textView.frame = bounds
        textView.textContainer?.containerSize = NSSize(width: bounds.width, height: .greatestFiniteMagnitude)
    }

    func apply(_ item: DesktopItem) {
        let size = CGFloat(item.fontSize ?? 18)
        textView.font = NSFont(name: item.fontName ?? "", size: size) ?? .systemFont(ofSize: size)
        textView.textColor = color(from: item.textColorHex)
        textView.alignment = {
            switch item.textAlignment {
            case .left, .none: return .left
            case .center: return .center
            case .right: return .right
            }
        }()
    }

    func setText(_ text: String) {
        textView.string = text
    }
}

final class ClearWebView: WKWebView {
    override var isOpaque: Bool { false }
}

final class WebContentView: NSView, WKNavigationDelegate {
    private let webView: ClearWebView
    private var item = DesktopItem(
        id: UUID(),
        name: "",
        enabled: true,
        order: 0,
        kind: .localHTML,
        placement: Placement(
            displayUUID: "",
            displayName: "",
            anchor: .topLeft,
            offsetX: 0,
            offsetY: 0,
            width: 1,
            height: 1
        )
    )
    private var loadedKey = ""
    private var loadToken = 0
    private var navigationTokens: [ObjectIdentifier: Int] = [:]
    var onFinish: (() -> Void)?
    var onFailure: ((String) -> Void)?

    override var isOpaque: Bool { false }

    override init(frame frameRect: NSRect) {
        let configuration = WKWebViewConfiguration()
        webView = ClearWebView(frame: frameRect, configuration: configuration)
        super.init(frame: frameRect)
        webView.navigationDelegate = self
        webView.underPageBackgroundColor = .clear
        webView.setValue(false, forKey: "drawsBackground")
        webView.allowsMagnification = false
        webView.autoresizingMask = [.width, .height]
        webView.frame = bounds
        autoresizesSubviews = true
        addSubview(webView)
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        webView.frame = bounds
    }

    func apply(_ item: DesktopItem) {
        self.item = item
        webView.pageZoom = CGFloat(item.zoom ?? 1)
        let key = contentKey(item)
        if key != loadedKey {
            loadedKey = key
            reload()
        }
    }

    func reload() {
        loadToken += 1
        let token = loadToken
        webView.stopLoading()
        load(item, token: token)
    }

    func showHTML(_ html: String) {
        loadToken += 1
        let token = loadToken
        item.zoom = 1
        webView.stopLoading()
        webView.pageZoom = 1
        remember(webView.loadHTMLString(html, baseURL: nil), token: token)
    }

    private func contentKey(_ item: DesktopItem) -> String {
        switch item.kind {
        case .localHTML:
            return "html:\(item.htmlPath ?? "")"
        case .svgURL:
            return "svg:\(item.remoteURL ?? "")"
        case .command, .commandHTML:
            return ""
        }
    }

    private func load(_ item: DesktopItem, token: Int) {
        guard token == loadToken else { return }
        webView.pageZoom = CGFloat(item.zoom ?? 1)
        switch item.kind {
        case .localHTML:
            let path = item.htmlPath ?? ""
            guard !path.isEmpty else {
                onFailure?("ファイルが指定されていません")
                return
            }
            var isDirectory: ObjCBool = false
            let url = URL(fileURLWithPath: path)
            guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory), !isDirectory.boolValue else {
                onFailure?("ファイルがありません")
                return
            }
            remember(webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent()), token: token)
        case .svgURL:
            guard let url = webURL(from: item.remoteURL) else {
                onFailure?("http または https の URL を指定してください")
                return
            }
            remember(webView.load(URLRequest(url: url)), token: token)
        case .command, .commandHTML:
            break
        }
    }

    private func remember(_ navigation: WKNavigation?, token: Int) {
        guard let navigation else { return }
        navigationTokens[ObjectIdentifier(navigation)] = token
    }

    private func isCurrent(_ navigation: WKNavigation?) -> Bool {
        guard let navigation else { return false }
        return navigationTokens[ObjectIdentifier(navigation)] == loadToken
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard isCurrent(navigation) else { return }
        navigationTokens[ObjectIdentifier(navigation)] = nil
        webView.pageZoom = CGFloat(item.zoom ?? 1)
        let script = "document.documentElement.style.background='transparent';if(document.body){document.body.style.background='transparent';document.body.style.margin='0';}"
        webView.evaluateJavaScript(script, completionHandler: nil)
        hideScrollers(in: webView)
        onFinish?()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish(navigation, error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        finish(navigation, error)
    }

    private func finish(_ navigation: WKNavigation?, _ error: Error) {
        guard isCurrent(navigation) else { return }
        if let navigation {
            navigationTokens[ObjectIdentifier(navigation)] = nil
        }
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        onFailure?(String(error.localizedDescription.prefix(500)))
    }

    private func hideScrollers(in view: NSView) {
        if let scroll = view as? NSScrollView {
            scroll.hasVerticalScroller = false
            scroll.hasHorizontalScroller = false
            scroll.drawsBackground = false
            scroll.backgroundColor = .clear
        }
        view.subviews.forEach(hideScrollers)
    }
}
