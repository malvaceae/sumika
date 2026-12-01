import AppKit

final class DesktopFrameView: NSView {
    static let minimumSize: CGFloat = 40
    private static let edgeWidth: CGFloat = 8

    var isEditing = false {
        didSet {
            guard isEditing != oldValue else { return }
            overlay.isHidden = !isEditing
        }
    }

    var title: String {
        get { overlay.title }
        set { overlay.title = newValue }
    }

    var content: NSView? {
        didSet {
            oldValue?.removeFromSuperview()
            guard let content else { return }
            content.translatesAutoresizingMaskIntoConstraints = false
            addSubview(content, positioned: .below, relativeTo: overlay)
            NSLayoutConstraint.activate([
                content.topAnchor.constraint(equalTo: topAnchor),
                content.leadingAnchor.constraint(equalTo: leadingAnchor),
                content.trailingAnchor.constraint(equalTo: trailingAnchor),
                content.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
        }
    }

    var onFrameCommit: ((NSRect) -> Void)?
    private(set) var isTracking = false
    private let overlay = EditingOverlayView()
    private var trackingArea: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        clipsToBounds = true
        overlay.isHidden = true
        overlay.translatesAutoresizingMaskIntoConstraints = false
        addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: topAnchor),
            overlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            overlay.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { nil }

    override var isOpaque: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard isEditing, frame.contains(point) else { return nil }
        return self
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseMoved(with event: NSEvent) {
        guard isEditing else { return }
        Self.cursor(for: handle(at: convert(event.locationInWindow, from: nil))).set()
    }

    override func mouseDown(with event: NSEvent) {
        guard isEditing, let window else { return }
        let handle = handle(at: convert(event.locationInWindow, from: nil))
        let startFrame = window.frame
        let startMouse = NSEvent.mouseLocation
        isTracking = true
        window.trackEvents(matching: [.leftMouseDragged, .leftMouseUp], timeout: .infinity, mode: .eventTracking) { event, stop in
            guard let event else { return }
            let mouse = NSEvent.mouseLocation
            let frame = handle.resized(startFrame, dx: mouse.x - startMouse.x, dy: mouse.y - startMouse.y, minimum: Self.minimumSize)
            window.setFrame(frame, display: true)
            if event.type == .leftMouseUp {
                stop.pointee = true
                self.isTracking = false
                self.onFrameCommit?(window.frame)
            }
        }
    }

    private func handle(at point: NSPoint) -> Handle {
        let left = point.x <= Self.edgeWidth
        let right = point.x >= bounds.width - Self.edgeWidth
        let bottom = point.y <= Self.edgeWidth
        let top = point.y >= bounds.height - Self.edgeWidth
        return Handle(
            horizontal: left ? .minimum : (right ? .maximum : .none),
            vertical: bottom ? .minimum : (top ? .maximum : .none)
        )
    }

    private static func cursor(for handle: Handle) -> NSCursor {
        switch (handle.horizontal, handle.vertical) {
        case (.none, .none):
            return .openHand
        case (_, .none):
            return .resizeLeftRight
        case (.none, _):
            return .resizeUpDown
        case (let horizontal, let vertical):
            if #available(macOS 15, *) {
                let position: NSCursor.FrameResizePosition = switch (horizontal, vertical) {
                case (.minimum, .minimum): .bottomLeft
                case (.minimum, _): .topLeft
                case (_, .minimum): .bottomRight
                default: .topRight
                }
                return .frameResize(position: position, directions: .all)
            }
            return .crosshair
        }
    }
}

private final class EditingOverlayView: NSView {
    var title = "" {
        didSet {
            guard title != oldValue else { return }
            needsDisplay = true
        }
    }

    override var isOpaque: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.25).setFill()
        bounds.fill()
        let border = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1))
        border.lineWidth = 2
        NSColor.controlAccentColor.setStroke()
        border.stroke()
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor.white,
        ]
        title.draw(at: NSPoint(x: 6, y: bounds.height - 18), withAttributes: attributes)
    }
}

private struct Handle {
    enum Edge {
        case none
        case minimum
        case maximum
    }

    var horizontal: Edge
    var vertical: Edge

    func resized(_ start: NSRect, dx: CGFloat, dy: CGFloat, minimum: CGFloat) -> NSRect {
        if horizontal == .none && vertical == .none {
            return start.offsetBy(dx: dx, dy: dy)
        }
        var minX = start.minX
        var maxX = start.maxX
        var minY = start.minY
        var maxY = start.maxY
        switch horizontal {
        case .minimum: minX = min(start.minX + dx, maxX - minimum)
        case .maximum: maxX = max(start.maxX + dx, minX + minimum)
        case .none: break
        }
        switch vertical {
        case .minimum: minY = min(start.minY + dy, maxY - minimum)
        case .maximum: maxY = max(start.maxY + dy, minY + minimum)
        case .none: break
        }
        return NSRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}
