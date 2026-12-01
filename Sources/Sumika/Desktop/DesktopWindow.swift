import AppKit

final class DesktopWindow: NSWindow {
    static var desktopLevel: NSWindow.Level {
        NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 5)
    }

    private var acceptsKey = false

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        isRestorable = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        setEditing(false)
    }

    override var canBecomeKey: Bool { acceptsKey }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    func setEditing(_ editing: Bool) {
        acceptsKey = editing
        ignoresMouseEvents = !editing
        level = editing ? .floating : Self.desktopLevel
    }
}
