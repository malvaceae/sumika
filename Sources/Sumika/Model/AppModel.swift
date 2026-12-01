import Foundation
import Observation

struct ItemStatus: Equatable, Sendable {
    var lastSuccess: Date?
    var lastError: String?
    var isRunning = false
}

@MainActor
@Observable
final class AppModel {
    private(set) var items: [DesktopItem]
    private(set) var displays: [DisplaySnapshot] = []
    private(set) var statuses: [UUID: ItemStatus] = [:]
    var isEditing = false
    var selectedItemID: UUID?
    var pendingDeletion: DesktopItem?

    @ObservationIgnored private let persist: (([DesktopItem]) throws -> Void)?
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored var onSaveError: ((any Error) -> Void)?

    init(items: [DesktopItem], persist: (([DesktopItem]) throws -> Void)?) {
        self.items = items
        self.persist = persist
        selectedItemID = items.first?.id
    }

    func item(id: UUID) -> DesktopItem? {
        items.first { $0.id == id }
    }

    func status(id: UUID) -> ItemStatus {
        statuses[id] ?? ItemStatus()
    }

    func update(_ item: DesktopItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }), items[index] != item else { return }
        items[index] = item
        scheduleSave()
    }

    @discardableResult
    func addItem(kind: ItemKind) -> DesktopItem {
        let display = displays.first
        let size = kind.initialSize
        let placement = Placement(
            displayUUID: display?.uuid ?? "",
            displayName: display?.name ?? "",
            anchor: .center,
            offsetX: 0,
            offsetY: 0,
            width: size.width,
            height: size.height
        )
        let item = DesktopItem.new(kind: kind, placement: placement)
        items.append(item)
        selectedItemID = item.id
        scheduleSave()
        return item
    }

    func requestDeletion(of id: UUID?) {
        guard let id else { return }
        pendingDeletion = item(id: id)
    }

    func delete(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items.remove(at: index)
        statuses[id] = nil
        if pendingDeletion?.id == id {
            pendingDeletion = nil
        }
        if selectedItemID == id {
            selectedItemID = items.indices.contains(index) ? items[index].id : items.last?.id
        }
        scheduleSave()
    }

    func setDisplays(_ displays: [DisplaySnapshot]) {
        if self.displays != displays {
            self.displays = displays
        }
        let refreshed = DisplayLayout.refreshingDisplayNames(of: items, displays: displays)
        if refreshed != items {
            items = refreshed
            scheduleSave()
        }
    }

    func setStatus(_ status: ItemStatus, for id: UUID) {
        guard items.contains(where: { $0.id == id }), statuses[id] != status else { return }
        statuses[id] = status
    }

    func frame(for item: DesktopItem) -> DisplayRect? {
        DisplayLayout.frame(for: item.placement, in: displays)
    }

    func isConnected(_ placement: Placement) -> Bool {
        DisplayLayout.display(for: placement, in: displays) != nil
    }

    func displayLabel(for placement: Placement) -> String {
        let name = placement.displayName.isEmpty ? "ディスプレイ未指定" : placement.displayName
        return isConnected(placement) ? name : "未接続: \(name)"
    }

    func commitFrame(_ frame: DisplayRect, for id: UUID) {
        guard var item = item(id: id) else { return }
        let center = DisplayPoint(x: frame.midX, y: frame.midY)
        let target = displays.first { $0.frame.contains(center) }
            ?? DisplayLayout.display(for: item.placement, in: displays)
        guard let target else { return }
        item.placement = PlacementMath.placement(
            fitting: frame,
            anchor: item.placement.anchor,
            on: target
        )
        update(item)
    }

    func saveNow() {
        saveTask?.cancel()
        saveTask = nil
        guard let persist else { return }
        do {
            try persist(items)
        } catch {
            Log.store.error("設定ファイルを保存できませんでした: \(error.localizedDescription, privacy: .public)")
            onSaveError?(error)
        }
    }

    private func scheduleSave() {
        guard persist != nil else { return }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch {
                return
            }
            self?.saveNow()
        }
    }
}
