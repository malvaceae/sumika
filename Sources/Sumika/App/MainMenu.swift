import AppKit

@MainActor
enum MainMenu {
    static func make(target: AppDelegate) -> NSMenu {
        let menu = NSMenu()
        menu.items = [
            submenu("Sumika", applicationItems(target: target)),
            submenu("ファイル", fileItems(target: target)),
            submenu("編集", editItems()),
            submenu("項目", itemItems(target: target)),
            submenu("ウインドウ", windowItems(), isWindowsMenu: true),
        ]
        return menu
    }

    private static func applicationItems(target: AppDelegate) -> [NSMenuItem] {
        let services = NSMenu(title: "サービス")
        NSApp.servicesMenu = services
        let servicesItem = NSMenuItem(title: "サービス", action: nil, keyEquivalent: "")
        servicesItem.submenu = services
        return [
            item("Sumikaについて", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
            .separator(),
            item("設定…", #selector(AppDelegate.showSettings(_:)), ",", target: target),
            .separator(),
            servicesItem,
            .separator(),
            item("Sumikaを隠す", #selector(NSApplication.hide(_:)), "h"),
            item("ほかを隠す", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            item("すべてを表示", #selector(NSApplication.unhideAllApplications(_:))),
            .separator(),
            item("Sumikaを終了", #selector(NSApplication.terminate(_:)), "q"),
        ]
    }

    private static func fileItems(target: AppDelegate) -> [NSMenuItem] {
        let shortcuts: [ItemKind: NSEvent.ModifierFlags] = [
            .command: [.command],
            .localHTML: [.command, .option],
            .htmlCommand: [.command, .control],
            .svgURL: [.command, .shift],
        ]
        let additions = ItemKind.allCases.map { kind in
            let menuItem = item("\(kind.title)を追加", #selector(AppDelegate.addItem(_:)), "n", shortcuts[kind] ?? [], target: target)
            menuItem.representedObject = kind.rawValue
            return menuItem
        }
        return additions + [.separator(), item("閉じる", #selector(NSWindow.performClose(_:)), "w")]
    }

    private static func editItems() -> [NSMenuItem] {
        [
            item("取り消す", Selector(("undo:")), "z"),
            item("やり直す", Selector(("redo:")), "z", [.command, .shift]),
            .separator(),
            item("カット", #selector(NSText.cut(_:)), "x"),
            item("コピー", #selector(NSText.copy(_:)), "c"),
            item("ペースト", #selector(NSText.paste(_:)), "v"),
            item("削除", #selector(NSText.delete(_:))),
            item("すべてを選択", #selector(NSText.selectAll(_:)), "a"),
        ]
    }

    private static func itemItems(target: AppDelegate) -> [NSMenuItem] {
        [
            item("今すぐ更新", #selector(AppDelegate.refreshAll(_:)), "r", target: target),
            item("配置を編集", #selector(AppDelegate.toggleEditing(_:)), "e", target: target),
            .separator(),
            item("削除…", #selector(AppDelegate.deleteSelectedItem(_:)), "\u{8}", target: target),
        ]
    }

    private static func windowItems() -> [NSMenuItem] {
        [
            item("しまう", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("ズーム", #selector(NSWindow.performZoom(_:))),
            .separator(),
            item("すべてを手前に移動", #selector(NSApplication.arrangeInFront(_:))),
        ]
    }

    private static func submenu(_ title: String, _ items: [NSMenuItem], isWindowsMenu: Bool = false) -> NSMenuItem {
        let menu = NSMenu(title: title)
        menu.items = items
        if isWindowsMenu {
            NSApp.windowsMenu = menu
        }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }

    private static func item(
        _ title: String,
        _ action: Selector,
        _ key: String = "",
        _ modifiers: NSEvent.ModifierFlags = [.command],
        target: AnyObject? = nil
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = key.isEmpty ? [] : modifiers
        item.target = target
        return item
    }
}
