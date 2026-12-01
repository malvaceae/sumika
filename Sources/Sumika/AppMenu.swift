import AppKit

extension SumikaController {
    func installMainMenu() {
        let main = NSMenu()
        main.addItem(topItem("Sumika", appMenu()))
        main.addItem(topItem("ファイル", fileMenu()))
        main.addItem(topItem("編集", editMenu()))
        main.addItem(topItem("項目", itemMenu()))
        main.addItem(topItem("ウインドウ", windowMenu()))
        NSApp.mainMenu = main
    }

    private func topItem(_ title: String, _ submenu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        submenu.title = title
        return item
    }

    private func appMenu() -> NSMenu {
        let menu = NSMenu(title: "Sumika")
        let about = NSMenuItem(title: "Sumikaについて", action: #selector(showAbout(_:)), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        menu.addItem(.separator())
        let settings = item("設定…", #selector(openSettings(_:)), ",", [.command])
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        let services = NSMenu()
        let servicesItem = NSMenuItem(title: "サービス", action: nil, keyEquivalent: "")
        servicesItem.submenu = services
        menu.addItem(servicesItem)
        NSApp.servicesMenu = services
        menu.addItem(.separator())
        menu.addItem(item("Sumikaを隠す", #selector(NSApplication.hide(_:)), "h", [.command]))
        menu.addItem(item("ほかを隠す", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]))
        menu.addItem(item("すべてを表示", #selector(NSApplication.unhideAllApplications(_:)), "", []))
        menu.addItem(.separator())
        menu.addItem(item("Sumikaを終了", #selector(NSApplication.terminate(_:)), "q", [.command]))
        return menu
    }

    private func fileMenu() -> NSMenu {
        let menu = NSMenu(title: "ファイル")
        for entry in [
            ("コマンドを追加", #selector(addCommand(_:)), "n", NSEvent.ModifierFlags.command),
            ("ローカルHTMLを追加", #selector(addHTML(_:)), "n", [.command, .option]),
            ("HTMLコマンドを追加", #selector(addCommandHTML(_:)), "n", [.command, .control]),
            ("SVG URLを追加", #selector(addSVG(_:)), "n", [.command, .shift]),
        ] as [(String, Selector, String, NSEvent.ModifierFlags)] {
            let entryItem = item(entry.0, entry.1, entry.2, entry.3)
            entryItem.target = self
            menu.addItem(entryItem)
        }
        menu.addItem(.separator())
        menu.addItem(item("閉じる", #selector(NSWindow.performClose(_:)), "w", [.command]))
        return menu
    }

    private func editMenu() -> NSMenu {
        let menu = NSMenu(title: "編集")
        menu.addItem(item("取り消す", Selector(("undo:")), "z", [.command]))
        menu.addItem(item("やり直す", Selector(("redo:")), "z", [.command, .shift]))
        menu.addItem(.separator())
        menu.addItem(item("カット", #selector(NSText.cut(_:)), "x", [.command]))
        menu.addItem(item("コピー", #selector(NSText.copy(_:)), "c", [.command]))
        menu.addItem(item("ペースト", #selector(NSText.paste(_:)), "v", [.command]))
        menu.addItem(item("削除", #selector(NSText.delete(_:)), "", []))
        menu.addItem(item("すべてを選択", #selector(NSText.selectAll(_:)), "a", [.command]))
        return menu
    }

    private func itemMenu() -> NSMenu {
        let menu = NSMenu(title: "項目")
        let refresh = item("今すぐ更新", #selector(refreshAll(_:)), "r", [.command])
        refresh.target = self
        menu.addItem(refresh)
        let edit = item("配置を編集", #selector(toggleEditing(_:)), "e", [.command])
        edit.target = self
        menu.addItem(edit)
        menu.addItem(.separator())
        let delete = item("削除", #selector(deleteSelectedItem(_:)), "\u{8}", [.command])
        delete.target = self
        menu.addItem(delete)
        return menu
    }

    private func windowMenu() -> NSMenu {
        let menu = NSMenu(title: "ウインドウ")
        menu.addItem(item("しまう", #selector(NSWindow.performMiniaturize(_:)), "m", [.command]))
        menu.addItem(item("ズーム", #selector(NSWindow.performZoom(_:)), "", []))
        menu.addItem(.separator())
        menu.addItem(item("すべてを手前に移動", #selector(NSApplication.arrangeInFront(_:)), "", []))
        NSApp.windowsMenu = menu
        return menu
    }

    private func item(_ title: String, _ action: Selector, _ key: String, _ modifiers: NSEvent.ModifierFlags) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        return item
    }

    @objc func showAbout(_ sender: Any?) {
        NSApp.orderFrontStandardAboutPanel(nil)
    }
}
