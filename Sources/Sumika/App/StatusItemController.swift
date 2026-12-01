import AppKit

@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let editItem: NSMenuItem
    private let loginItem: NSMenuItem
    private let isEditing: () -> Bool

    init(target: AppDelegate, isEditing: @escaping () -> Bool) {
        self.isEditing = isEditing
        editItem = NSMenuItem(title: "配置を編集", action: #selector(AppDelegate.toggleEditing(_:)), keyEquivalent: "")
        loginItem = NSMenuItem(title: "ログイン時に開く", action: #selector(AppDelegate.toggleLoginItem(_:)), keyEquivalent: "")
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        let refresh = NSMenuItem(title: "今すぐ更新", action: #selector(AppDelegate.refreshAll(_:)), keyEquivalent: "")
        let settings = NSMenuItem(title: "設定…", action: #selector(AppDelegate.showSettings(_:)), keyEquivalent: "")
        let quit = NSMenuItem(title: "終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        for item in [refresh, settings, editItem, loginItem] {
            item.target = target
        }
        menu.items = [refresh, .separator(), settings, editItem, .separator(), loginItem, .separator(), quit]
        statusItem.menu = menu
        statusItem.button?.image = Self.icon()
        statusItem.button?.toolTip = "Sumika"
    }

    func menuWillOpen(_ menu: NSMenu) {
        editItem.state = isEditing() ? .on : .off
        switch LoginItem.state {
        case .enabled:
            loginItem.state = .on
            loginItem.title = "ログイン時に開く"
        case .requiresApproval:
            loginItem.state = .mixed
            loginItem.title = "ログイン時に開く (システム設定での承認が必要)"
        case .disabled:
            loginItem.state = .off
            loginItem.title = "ログイン時に開く"
        }
    }

    private static func icon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let card = NSBezierPath(roundedRect: NSRect(x: 1, y: 4, width: 16, height: 10), xRadius: 2, yRadius: 2)
            NSColor(srgbRed: 0.953, green: 0.933, blue: 0.902, alpha: 1).setFill()
            card.fill()
            NSColor(srgbRed: 0.35, green: 0.32, blue: 0.28, alpha: 1).setStroke()
            card.lineWidth = 0.8
            card.stroke()
            NSColor(srgbRed: 0.878, green: 0.478, blue: 0.239, alpha: 1).setFill()
            NSBezierPath(ovalIn: NSRect(x: 3, y: 7.4, width: 4.4, height: 4.4)).fill()
            return true
        }
        image.accessibilityDescription = "Sumika"
        return image
    }
}
