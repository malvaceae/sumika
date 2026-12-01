import AppKit
import UniformTypeIdentifiers

final class SettingsViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate, NSToolbarDelegate {
    private let model: SumikaController
    private let table = NSTableView()
    private let enabledCheckbox = NSButton(checkboxWithTitle: "表示する", target: nil, action: nil)
    private let nameField = NSTextField()
    private let kindLabel = NSTextField(labelWithString: "")
    private let intervalField = NSTextField()
    private let commandField = NSTextField()
    private let fontButton = NSButton()
    private let colorWell = NSColorWell()
    private let alignmentControl = NSSegmentedControl()
    private let htmlField = NSTextField()
    private let htmlButton = NSButton(title: "選択…", target: nil, action: nil)
    private let urlField = NSTextField()
    private let zoomField = NSTextField()
    private let displayPopup = NSPopUpButton()
    private var anchorButtons: [ScreenAnchor: NSButton] = [:]
    private let offsetXField = NSTextField()
    private let offsetYField = NSTextField()
    private let offsetXTitle = NSTextField(labelWithString: "右へ")
    private let offsetYTitle = NSTextField(labelWithString: "上へ")
    private let widthField = NSTextField()
    private let heightField = NSTextField()
    private let statusLabel = NSTextField(labelWithString: "")
    private let errorLabel = NSTextField(wrappingLabelWithString: "")
    private var formStack: NSStackView?
    private let emptyLabel = NSTextField(wrappingLabelWithString: "項目がありません")
    private var contentRows: [ItemKind: [NSView]] = [:]
    private var commandEntryRow: NSView?
    private var populating = false
    private var pendingSelection: UUID?
    private var editToolbarItem: NSToolbarItem?
    private var deleteButton: NSButton?
    private var editButton: NSButton?

    var selectedItemID: UUID? { selectedItem?.id }

    init(model: SumikaController) {
        self.model = model
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func loadView() {
        let split = NSSplitView()
        split.isVertical = true
        split.dividerStyle = .thin
        view = split

        let sidebar = NSView()
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.automaticallyAdjustsContentInsets = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name"))
        column.title = "項目"
        table.addTableColumn(column)
        table.headerView = nil
        table.dataSource = self
        table.delegate = self
        table.style = .sourceList
        table.rowHeight = 40
        table.allowsEmptySelection = false
        scroll.documentView = table
        sidebar.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: sidebar.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: sidebar.bottomAnchor),
        ])

        let formScroll = NSScrollView()
        formScroll.drawsBackground = false
        formScroll.hasVerticalScroller = true
        formScroll.autohidesScrollers = true
        formScroll.automaticallyAdjustsContentInsets = true
        let document = TopAlignedDocument()
        document.translatesAutoresizingMaskIntoConstraints = false
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 22
        stack.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(stack)
        formStack = stack
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.isHidden = true
        document.addSubview(emptyLabel)
        formScroll.documentView = document
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: document.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 24),
            emptyLabel.topAnchor.constraint(equalTo: document.topAnchor, constant: 16),
            emptyLabel.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: document.trailingAnchor, constant: -24),
            document.widthAnchor.constraint(equalTo: formScroll.contentView.widthAnchor),
        ])

        configureFields()
        let commandNote = NSTextField(wrappingLabelWithString: "この文字列をシェルで実行します。結果は 65536 文字まで表示し、失敗した理由は「状態」に出します。")
        let htmlCommandNote = NSTextField(wrappingLabelWithString: "この文字列をシェルで実行し、結果を HTML として表示します。結果は 65536 文字までで、失敗した理由は「状態」に出します。")
        let commandEntry = labeled("コマンド", commandField)
        commandEntryRow = commandEntry
        let commandRows = [
            noteRow(commandNote),
            labeled("フォント", fontButton),
            labeled("文字色", colorWell),
            labeled("揃え", alignmentControl),
        ]
        let htmlCommandRows = [noteRow(htmlCommandNote)]
        let htmlRow = NSStackView()
        htmlRow.orientation = .horizontal
        htmlRow.spacing = 8
        htmlRow.addArrangedSubview(htmlField)
        htmlRow.addArrangedSubview(htmlButton)
        let htmlRows = [labeled("ファイル", htmlRow)]
        let svgRows = [
            labeled("URL", urlField),
            labeledNumber("倍率", zoomField, unit: "%"),
        ]
        contentRows = [.command: commandRows, .localHTML: htmlRows, .commandHTML: htmlCommandRows, .svgURL: svgRows]

        stack.addArrangedSubview(section("項目", [
            labeled("表示", enabledCheckbox),
            labeled("名前", nameField),
            labeled("種類", kindLabel),
            labeledNumber("更新間隔", intervalField, unit: "秒"),
        ]))
        stack.addArrangedSubview(section("内容", [commandEntry] + commandRows + htmlCommandRows + htmlRows + svgRows))
        stack.addArrangedSubview(section("配置", [
            labeled("ディスプレイ", displayPopup),
            labeled("基準", anchorGrid()),
            labeledNumber(offsetXTitle, offsetXField, unit: "pt"),
            labeledNumber(offsetYTitle, offsetYField, unit: "pt"),
            labeledNumber("幅", widthField, unit: "pt"),
            labeledNumber("高さ", heightField, unit: "pt"),
        ]))
        errorLabel.preferredMaxLayoutWidth = 280
        errorLabel.textColor = .systemRed
        errorLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        errorLabel.isHidden = true
        let statusColumn = NSStackView(views: [statusLabel, errorLabel])
        statusColumn.orientation = .vertical
        statusColumn.alignment = .leading
        statusColumn.spacing = 4
        stack.addArrangedSubview(section("状態", [
            labeled("最終更新", statusColumn),
        ]))

        split.addArrangedSubview(sidebar)
        split.addArrangedSubview(formScroll)
        sidebar.widthAnchor.constraint(equalToConstant: 230).isActive = true
    }

    func installToolbar(on window: NSWindow) {
        let toolbar = NSToolbar(identifier: "settings")
        toolbar.delegate = self
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
        noteModelChanged()
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.init("add"), .init("delete"), .flexibleSpace, .init("edit")]
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.init("add"), .init("delete"), .flexibleSpace, .init("edit")]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch itemIdentifier.rawValue {
        case "add":
            return iconItem(itemIdentifier, symbol: "plus", label: "追加", action: #selector(showAddMenu(_:)), target: self)
        case "delete":
            let button = iconButton(symbol: "minus", label: "削除", action: #selector(SumikaController.deleteSelectedItem(_:)), target: model)
            deleteButton = button
            return iconItem(itemIdentifier, button: button, label: "削除")
        case "edit":
            let button = iconButton(symbol: "arrow.up.and.down.and.arrow.left.and.right", label: "配置を編集", action: #selector(SumikaController.toggleEditing(_:)), target: model)
            editButton = button
            let item = iconItem(itemIdentifier, button: button, label: "配置を編集")
            editToolbarItem = item
            return item
        default:
            return nil
        }
    }

    @objc private func showAddMenu(_ sender: NSButton) {
        let menu = NSMenu()
        for entry in [
            ("コマンド", #selector(SumikaController.addCommand(_:))),
            ("ローカルHTML", #selector(SumikaController.addHTML(_:))),
            ("HTMLコマンド", #selector(SumikaController.addCommandHTML(_:))),
            ("SVG URL", #selector(SumikaController.addSVG(_:))),
        ] {
            let item = NSMenuItem(title: entry.0, action: entry.1, keyEquivalent: "")
            item.target = model
            menu.addItem(item)
        }
        let width = menu.size.width
        menu.popUp(positioning: nil, at: NSPoint(x: -width, y: 0), in: sender)
    }

    func validateToolbarItem(_ item: NSToolbarItem) -> Bool {
        if item.itemIdentifier.rawValue == "delete" {
            return selectedItem != nil
        }
        if item.itemIdentifier.rawValue == "edit" {
            item.label = model.editing ? "編集を終了" : "配置を編集"
        }
        return true
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        noteModelChanged()
        if let pendingSelection {
            select(pendingSelection)
        } else if table.selectedRow < 0, !sortedItems.isEmpty {
            table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }
    }

    func select(_ id: UUID) {
        pendingSelection = id
        guard isViewLoaded else { return }
        if let row = sortedItems.firstIndex(where: { $0.id == id }) {
            table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
            table.scrollRowToVisible(row)
        }
    }

    func noteModelChanged() {
        guard isViewLoaded else { return }
        let selected = selectedItem?.id ?? pendingSelection
        table.reloadData()
        if let selected, let row = sortedItems.firstIndex(where: { $0.id == selected }) {
            table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        } else if !sortedItems.isEmpty, table.selectedRow < 0 {
            table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }
        let editLabel = model.editing ? "編集を終了" : "配置を編集"
        editToolbarItem?.label = editLabel
        editButton?.toolTip = editLabel
        deleteButton?.isEnabled = selectedItem != nil
        updateEmptyState()
        populate()
    }

    func refreshStatus() {
        guard isViewLoaded, !populating else { return }
        guard let item = selectedItem else {
            statusLabel.stringValue = ""
            errorLabel.stringValue = ""
            errorLabel.isHidden = true
            return
        }
        if let date = model.statuses[item.id]?.lastRefresh {
            statusLabel.stringValue = date.formatted(date: .abbreviated, time: .standard)
            statusLabel.textColor = .labelColor
        } else {
            statusLabel.stringValue = "まだ更新していません"
            statusLabel.textColor = .secondaryLabelColor
        }
        if let error = model.statuses[item.id]?.lastError, !error.isEmpty {
            errorLabel.stringValue = error
            errorLabel.isHidden = false
        } else {
            errorLabel.stringValue = ""
            errorLabel.isHidden = true
        }
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        sortedItems.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let item = sortedItems[row]
        let identifier = NSUserInterfaceItemIdentifier("item")
        let cell = tableView.makeView(withIdentifier: identifier, owner: self) as? ItemSidebarCell ?? ItemSidebarCell()
        cell.identifier = identifier
        cell.configure(item, display: model.displayLabel(for: item))
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        populate()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard !populating, let field = obj.object as? NSTextField, var item = selectedItem else { return }
        switch field {
        case nameField:
            item.name = field.stringValue
        case intervalField:
            let text = field.stringValue.trimmingCharacters(in: .whitespaces)
            if text.isEmpty {
                item.refreshInterval = nil
            } else if let value = Double(text), value > 0 {
                item.refreshInterval = RefreshInterval.normalized(value)
            }
        case commandField:
            item.command = field.stringValue
        case htmlField:
            item.htmlPath = field.stringValue
        case urlField:
            item.remoteURL = field.stringValue
        case zoomField:
            if let value = Double(field.stringValue), value > 0 { item.zoom = value / 100 }
        case offsetXField:
            if let value = Double(field.stringValue) { item.placement.offsetX = value }
        case offsetYField:
            if let value = Double(field.stringValue) { item.placement.offsetY = value }
        case widthField:
            if let value = Double(field.stringValue), value > 0 { item.placement.width = value }
        case heightField:
            if let value = Double(field.stringValue), value > 0 { item.placement.height = value }
        default:
            return
        }
        model.update(item.id) { $0 = item }
    }

    @objc private func toggleEnabled() {
        guard !populating, let id = selectedItem?.id else { return }
        model.update(id) { $0.enabled = enabledCheckbox.state == .on }
    }

    @objc private func chooseHTML() {
        guard let id = selectedItem?.id else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.html]
        panel.allowsOtherFileTypes = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        htmlField.stringValue = url.path
        model.update(id) { $0.htmlPath = url.path }
    }

    @objc private func displayChanged() {
        guard !populating, let id = selectedItem?.id, let uuid = displayPopup.selectedItem?.representedObject as? String else { return }
        guard let display = model.displays.first(where: { $0.uuid.compare(uuid, options: .caseInsensitive) == .orderedSame }) else { return }
        model.update(id) { item in
            item.placement.displayUUID = display.uuid
            item.placement.displayName = display.name
            item.placement.legacyDisplayID = nil
        }
    }

    @objc private func anchorPicked(_ sender: NSButton) {
        guard !populating, let id = selectedItem?.id, ScreenAnchor.allCases.indices.contains(sender.tag) else { return }
        let anchor = ScreenAnchor.allCases[sender.tag]
        model.update(id) { $0.placement.anchor = anchor }
    }

    @objc private func alignmentChanged() {
        guard !populating, let id = selectedItem?.id else { return }
        let alignment: TextAlignmentSetting
        switch alignmentControl.selectedSegment {
        case 1: alignment = .center
        case 2: alignment = .right
        default: alignment = .left
        }
        model.update(id) { $0.textAlignment = alignment }
    }

    private var sortedItems: [DesktopItem] {
        model.items.sorted { $0.order < $1.order }
    }

    private var selectedItem: DesktopItem? {
        let row = table.selectedRow
        guard row >= 0, row < sortedItems.count else { return nil }
        return sortedItems[row]
    }

    private func populate() {
        populating = true
        defer { populating = false }
        guard let item = selectedItem else { return }
        pendingSelection = item.id
        enabledCheckbox.state = item.enabled ? .on : .off
        nameField.stringValue = item.name
        kindLabel.stringValue = kindTitle(item.kind)
        if let interval = item.refreshInterval, interval > 0 {
            intervalField.stringValue = numberString(interval)
        } else {
            intervalField.stringValue = ""
        }
        commandField.stringValue = item.command ?? ""
        let font = resolvedFont(item)
        fontButton.title = fontTitle(font)
        fontButton.font = NSFont(name: font.fontName, size: NSFont.systemFontSize) ?? .systemFont(ofSize: NSFont.systemFontSize)
        colorWell.color = color(from: item.textColorHex)
        alignmentControl.selectedSegment = alignmentIndex(item.textAlignment)
        htmlField.stringValue = item.htmlPath ?? ""
        urlField.stringValue = item.remoteURL ?? ""
        zoomField.stringValue = numberString((item.zoom ?? 1) * 100)
        offsetXTitle.stringValue = item.placement.anchor.horizontalOffsetTitle
        offsetYTitle.stringValue = item.placement.anchor.verticalOffsetTitle
        offsetXField.stringValue = numberString(item.placement.offsetX)
        offsetYField.stringValue = numberString(item.placement.offsetY)
        widthField.stringValue = numberString(item.placement.width)
        heightField.stringValue = numberString(item.placement.height)
        refillDisplayPopup(item)
        showAnchor(item.placement.anchor)
        for (kind, rows) in contentRows {
            let hidden = kind != item.kind
            rows.forEach { $0.isHidden = hidden }
        }
        commandEntryRow?.isHidden = item.kind != .command && item.kind != .commandHTML
        updateEmptyState()
        refreshStatus()
    }

    private func updateEmptyState() {
        let hasItem = selectedItem != nil
        formStack?.isHidden = !hasItem
        emptyLabel.isHidden = hasItem
    }

    private func refillDisplayPopup(_ item: DesktopItem) {
        displayPopup.removeAllItems()
        for display in model.displays {
            displayPopup.addItem(withTitle: display.name)
            displayPopup.lastItem?.representedObject = display.uuid
        }
        let connected = model.displays.contains {
            $0.uuid.compare(item.placement.displayUUID, options: .caseInsensitive) == .orderedSame
        }
        if !connected {
            displayPopup.addItem(withTitle: "未接続: \(item.placement.displayName)")
            displayPopup.lastItem?.representedObject = item.placement.displayUUID
        }
        if let index = displayPopup.itemArray.firstIndex(where: {
            ($0.representedObject as? String)?.compare(item.placement.displayUUID, options: .caseInsensitive) == .orderedSame
        }) {
            displayPopup.selectItem(at: index)
        }
    }

    private func showAnchor(_ anchor: ScreenAnchor) {
        for (value, button) in anchorButtons {
            let selected = value == anchor
            button.state = selected ? .on : .off
            button.image = symbol(selected ? "circle.fill" : "circle", value.label)
            button.contentTintColor = selected ? .controlAccentColor : .tertiaryLabelColor
        }
    }

    private func anchorGrid() -> NSView {
        let order: [[ScreenAnchor]] = [
            [.topLeft, .top, .topRight],
            [.left, .center, .right],
            [.bottomLeft, .bottom, .bottomRight],
        ]
        let grid = NSStackView()
        grid.orientation = .vertical
        grid.spacing = 2
        grid.alignment = .leading
        for rowAnchors in order {
            let row = NSStackView()
            row.orientation = .horizontal
            row.spacing = 2
            for anchor in rowAnchors {
                let button = NSButton()
                button.setButtonType(.pushOnPushOff)
                button.bezelStyle = .smallSquare
                button.image = symbol("circle.fill", anchor.label)
                button.imagePosition = .imageOnly
                button.toolTip = anchor.label
                button.setAccessibilityLabel(anchor.label)
                button.target = self
                button.action = #selector(anchorPicked(_:))
                button.tag = ScreenAnchor.allCases.firstIndex(of: anchor) ?? 0
                button.translatesAutoresizingMaskIntoConstraints = false
                button.widthAnchor.constraint(equalToConstant: 22).isActive = true
                button.heightAnchor.constraint(equalToConstant: 22).isActive = true
                anchorButtons[anchor] = button
                row.addArrangedSubview(button)
            }
            grid.addArrangedSubview(row)
        }
        return grid
    }

    private func configureFields() {
        let wide = [nameField, commandField, htmlField, urlField]
        let narrow = [intervalField, zoomField, offsetXField, offsetYField, widthField, heightField]
        for field in wide + narrow {
            field.delegate = self
            field.translatesAutoresizingMaskIntoConstraints = false
        }
        for field in wide {
            field.widthAnchor.constraint(equalToConstant: 280).isActive = true
        }
        for field in narrow {
            field.widthAnchor.constraint(equalToConstant: 72).isActive = true
        }
        commandField.cell?.wraps = true
        commandField.maximumNumberOfLines = 4
        commandField.heightAnchor.constraint(equalToConstant: 52).isActive = true
        intervalField.placeholderString = "空なら一度だけ"
        enabledCheckbox.target = self
        enabledCheckbox.action = #selector(toggleEnabled)
        htmlButton.target = self
        htmlButton.action = #selector(chooseHTML)
        htmlButton.bezelStyle = .rounded
        displayPopup.target = self
        displayPopup.action = #selector(displayChanged)
        alignmentControl.segmentCount = 3
        alignmentControl.trackingMode = .selectOne
        let alignments = [("text.alignleft", "左"), ("text.aligncenter", "中央"), ("text.alignright", "右")]
        for (index, entry) in alignments.enumerated() {
            alignmentControl.setImage(symbol(entry.0, entry.1), forSegment: index)
            alignmentControl.setToolTip(entry.1, forSegment: index)
            alignmentControl.setWidth(36, forSegment: index)
        }
        alignmentControl.target = self
        alignmentControl.action = #selector(alignmentChanged)
        kindLabel.textColor = .secondaryLabelColor
        fontButton.translatesAutoresizingMaskIntoConstraints = false
        fontButton.widthAnchor.constraint(equalToConstant: 280).isActive = true
        fontButton.bezelStyle = .rounded
        fontButton.alignment = .center
        fontButton.lineBreakMode = .byTruncatingTail
        fontButton.target = self
        fontButton.action = #selector(chooseFont(_:))
        colorWell.target = self
        colorWell.action = #selector(colorChanged(_:))
        colorWell.widthAnchor.constraint(equalToConstant: 44).isActive = true
        colorWell.heightAnchor.constraint(equalToConstant: 24).isActive = true
    }

    @objc private func chooseFont(_ sender: Any?) {
        guard let item = selectedItem else { return }
        let manager = NSFontManager.shared
        manager.setSelectedFont(resolvedFont(item), isMultiple: false)
        manager.target = self
        manager.orderFrontFontPanel(sender)
    }

    @objc func changeFont(_ sender: Any?) {
        guard !populating, let manager = sender as? NSFontManager, let id = selectedItem?.id, let item = selectedItem else { return }
        let font = manager.convert(resolvedFont(item))
        model.update(id) {
            $0.fontName = font.fontName
            $0.fontSize = Double(font.pointSize)
        }
    }

    @objc private func colorChanged(_ sender: NSColorWell) {
        guard !populating, let id = selectedItem?.id else { return }
        let value = hex(from: sender.color)
        model.update(id) { $0.textColorHex = value }
    }

    private func resolvedFont(_ item: DesktopItem) -> NSFont {
        let size = CGFloat(item.fontSize ?? 24)
        if let name = item.fontName, let font = NSFont(name: name, size: size) {
            return font
        }
        return .systemFont(ofSize: size)
    }

    private func fontTitle(_ font: NSFont) -> String {
        let name = font.displayName ?? font.familyName ?? font.fontName
        return "\(name) \(numberString(Double(font.pointSize)))"
    }

    private func section(_ title: String, _ rows: [NSView]) -> NSView {
        let header = NSTextField(labelWithString: title)
        header.font = .systemFont(ofSize: 13, weight: .semibold)
        let stack = NSStackView(views: [header] + rows)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        return stack
    }

    private func labeledNumber(_ title: String, _ field: NSTextField, unit: String) -> NSView {
        labeledNumber(NSTextField(labelWithString: title), field, unit: unit)
    }

    private func labeledNumber(_ titleLabel: NSTextField, _ field: NSTextField, unit: String) -> NSView {
        let unitLabel = NSTextField(labelWithString: unit)
        unitLabel.textColor = .secondaryLabelColor
        let pair = NSStackView(views: [field, unitLabel])
        pair.orientation = .horizontal
        pair.alignment = .firstBaseline
        pair.spacing = 6
        titleLabel.alignment = .right
        titleLabel.textColor = .secondaryLabelColor
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        pair.translatesAutoresizingMaskIntoConstraints = false
        let row = NSStackView(views: [titleLabel, pair])
        row.orientation = .horizontal
        row.alignment = .firstBaseline
        row.spacing = 12
        titleLabel.widthAnchor.constraint(equalToConstant: 88).isActive = true
        return row
    }

    private func noteRow(_ text: NSTextField) -> NSView {
        text.preferredMaxLayoutWidth = 280
        text.textColor = .secondaryLabelColor
        text.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        return labeled("", text)
    }

    private func labeled(_ title: String, _ control: NSView) -> NSView {
        let label = NSTextField(labelWithString: title)
        label.alignment = .right
        label.textColor = .secondaryLabelColor
        label.translatesAutoresizingMaskIntoConstraints = false
        control.translatesAutoresizingMaskIntoConstraints = false
        let row = NSStackView(views: [label, control])
        row.orientation = .horizontal
        row.alignment = .firstBaseline
        row.spacing = 12
        label.widthAnchor.constraint(equalToConstant: 88).isActive = true
        return row
    }

    private func iconItem(_ identifier: NSToolbarItem.Identifier, symbol name: String, label: String, action: Selector, target: AnyObject) -> NSToolbarItem {
        let button = iconButton(symbol: name, label: label, action: action, target: target)
        return iconItem(identifier, button: button, label: label)
    }

    private func iconItem(_ identifier: NSToolbarItem.Identifier, button: NSButton, label: String) -> NSToolbarItem {
        let item = NSToolbarItem(itemIdentifier: identifier)
        item.view = button
        item.label = label
        let size = NSSize(width: 32, height: 24)
        item.minSize = size
        item.maxSize = size
        return item
    }

    private func iconButton(symbol name: String, label: String, action: Selector, target: AnyObject) -> NSButton {
        let button = NSButton()
        button.bezelStyle = .texturedRounded
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.image = symbol(name, label)
        button.toolTip = label
        button.target = target
        button.action = action
        button.setFrameSize(NSSize(width: 32, height: 24))
        return button
    }

    private func symbol(_ name: String, _ description: String) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
        let image = NSImage(systemSymbolName: name, accessibilityDescription: description)?
            .withSymbolConfiguration(configuration)
        image?.isTemplate = true
        return image
    }

    private func numberString(_ value: Double) -> String {
        if value == value.rounded() {
            return String(Int(value))
        }
        return String(value)
    }

    private func kindTitle(_ kind: ItemKind) -> String {
        switch kind {
        case .command: "コマンド"
        case .localHTML: "ローカルHTML"
        case .commandHTML: "HTMLコマンド"
        case .svgURL: "SVG URL"
        }
    }

    private func alignmentIndex(_ alignment: TextAlignmentSetting?) -> Int {
        switch alignment {
        case .center: 1
        case .right: 2
        default: 0
        }
    }
}

private final class TopAlignedDocument: NSView {
    override var isFlipped: Bool { true }
}

private final class ItemSidebarCell: NSTableCellView {
    private let subtitleField = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        let image = NSImageView()
        image.translatesAutoresizingMaskIntoConstraints = false
        let title = NSTextField(labelWithString: "")
        title.translatesAutoresizingMaskIntoConstraints = false
        title.lineBreakMode = .byTruncatingTail
        title.font = .systemFont(ofSize: 13)
        subtitleField.translatesAutoresizingMaskIntoConstraints = false
        subtitleField.font = .systemFont(ofSize: 11)
        subtitleField.textColor = .secondaryLabelColor
        subtitleField.lineBreakMode = .byTruncatingTail
        addSubview(image)
        addSubview(title)
        addSubview(subtitleField)
        imageView = image
        textField = title
        NSLayoutConstraint.activate([
            image.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            image.centerYAnchor.constraint(equalTo: centerYAnchor),
            image.widthAnchor.constraint(equalToConstant: 16),
            image.heightAnchor.constraint(equalToConstant: 16),
            title.leadingAnchor.constraint(equalTo: image.trailingAnchor, constant: 6),
            title.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            title.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            subtitleField.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            subtitleField.trailingAnchor.constraint(equalTo: title.trailingAnchor),
            subtitleField.topAnchor.constraint(equalTo: title.bottomAnchor, constant: -1),
        ])
    }

    required init?(coder: NSCoder) { nil }

    func configure(_ item: DesktopItem, display: String) {
        textField?.stringValue = item.name
        subtitleField.stringValue = display
        let symbolName: String
        switch item.kind {
        case .command: symbolName = "terminal"
        case .localHTML: symbolName = "doc.richtext"
        case .commandHTML: symbolName = "chevron.left.forwardslash.chevron.right"
        case .svgURL: symbolName = "photo"
        }
        imageView?.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
        imageView?.contentTintColor = .secondaryLabelColor
    }
}
