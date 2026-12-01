import AppKit
import Observation
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate, NSToolbarDelegate {
    private static let addItem = NSToolbarItem.Identifier("add")
    private static let deleteItem = NSToolbarItem.Identifier("delete")
    private static let editItem = NSToolbarItem.Identifier("edit")

    private let model: AppModel
    private var window: NSWindow?
    private weak var deleteButton: NSToolbarItem?
    private weak var editButton: NSButton?

    init(model: AppModel) {
        self.model = model
    }

    func show() {
        NSApp.setActivationPolicy(.regular)
        let window = window ?? makeWindow()
        self.window = window
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        NSApp.setActivationPolicy(.accessory)
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, Self.addItem, Self.deleteItem, Self.editItem]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier identifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        switch identifier {
        case Self.addItem:
            let item = NSMenuToolbarItem(itemIdentifier: identifier)
            item.label = "追加"
            item.toolTip = "項目を追加"
            item.image = NSImage(systemSymbolName: "plus", accessibilityDescription: "追加")
            item.menu = addMenu()
            return item
        case Self.deleteItem:
            let item = NSToolbarItem(itemIdentifier: identifier)
            item.label = "削除"
            item.toolTip = "選んだ項目を削除"
            item.image = NSImage(systemSymbolName: "minus", accessibilityDescription: "削除")
            item.isBordered = true
            item.autovalidates = false
            item.target = self
            item.action = #selector(deleteSelection(_:))
            deleteButton = item
            refreshToolbar()
            return item
        case Self.editItem:
            let button = NSButton(
                image: NSImage(systemSymbolName: "arrow.up.and.down.and.arrow.left.and.right", accessibilityDescription: "配置を編集")!,
                target: self,
                action: #selector(toggleEditing(_:))
            )
            button.setButtonType(.pushOnPushOff)
            button.bezelStyle = .toolbar
            editButton = button
            let item = NSToolbarItem(itemIdentifier: identifier)
            item.label = "配置を編集"
            item.view = button
            refreshToolbar()
            return item
        default:
            return nil
        }
    }

    @objc private func addItem(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let kind = ItemKind(rawValue: raw) else { return }
        model.addItem(kind: kind)
    }

    @objc private func deleteSelection(_ sender: Any?) {
        model.requestDeletion(of: model.selectedItemID)
    }

    @objc private func toggleEditing(_ sender: NSButton) {
        model.isEditing = sender.state == .on
    }

    private func makeWindow() -> NSWindow {
        let split = NSSplitViewController()
        let sidebar = NSSplitViewItem(sidebarWithViewController: NSHostingController(rootView: SettingsSidebar(model: model)))
        sidebar.minimumThickness = 200
        sidebar.maximumThickness = 320
        sidebar.canCollapse = false
        sidebar.allowsFullHeightLayout = false
        let detail = NSSplitViewItem(viewController: NSHostingController(rootView: SettingsDetail(model: model)))
        detail.minimumThickness = 440
        split.splitViewItems = [sidebar, detail]

        let window = SettingsWindow(contentViewController: split)
        window.title = "設定"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.toolbarStyle = .unified
        let toolbar = NSToolbar(identifier: "Settings")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        window.toolbar = toolbar
        window.setContentSize(NSSize(width: 820, height: 560))
        window.contentMinSize = NSSize(width: 680, height: 420)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setFrameAutosaveName("Settings")
        if !window.setFrameUsingName("Settings") {
            window.center()
        }
        observeModel()
        return window
    }

    private func addMenu() -> NSMenu {
        let menu = NSMenu()
        for kind in ItemKind.allCases {
            let item = NSMenuItem(title: kind.title, action: #selector(addItem(_:)), keyEquivalent: "")
            item.image = NSImage(systemSymbolName: kind.symbolName, accessibilityDescription: nil)
            item.representedObject = kind.rawValue
            item.target = self
            menu.addItem(item)
        }
        return menu
    }

    private func observeModel() {
        withObservationTracking {
            refreshToolbar()
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.window != nil else { return }
                self.observeModel()
            }
        }
    }

    private func refreshToolbar() {
        deleteButton?.isEnabled = model.selectedItemID != nil
        editButton?.state = model.isEditing ? .on : .off
        editButton?.toolTip = model.isEditing ? "配置の編集を終える" : "デスクトップ上で項目を動かす"
    }
}

private final class SettingsWindow: NSWindow {
    override func sendEvent(_ event: NSEvent) {
        let editingField = event.type == .leftMouseDown ? editingTextField : nil
        super.sendEvent(event)
        guard let editingField, editingTextField === editingField else { return }
        let point = editingField.convert(event.locationInWindow, from: nil)
        if !editingField.bounds.contains(point) {
            makeFirstResponder(nil)
        }
    }

    private var editingTextField: NSView? {
        guard let textView = firstResponder as? NSTextView else { return nil }
        if textView.isFieldEditor {
            return textView.delegate as? NSView
        }
        return textView
    }
}
