import Foundation
import Testing
@testable import Sumika

@MainActor
struct AppModelTests {
    private let main = DisplaySnapshot(uuid: "MAIN", name: "メイン", frame: DisplayRect(x: 0, y: 0, width: 1440, height: 900))
    private let external = DisplaySnapshot(uuid: "EXT", name: "外付け", frame: DisplayRect(x: 1440, y: 0, width: 1920, height: 1080))

    @Test func itemOnMissingDisplayKeepsItsPlacementAndHasNoFrame() {
        let item = DesktopItem.new(kind: .svgURL, placement: .sample(display: "EXT", anchor: .bottomRight, offsetX: 10, offsetY: 40))
        let model = AppModel(items: [item], persist: nil)
        model.setDisplays([main])
        #expect(model.items == [item])
        #expect(model.frame(for: item) == nil)
        #expect(model.displayLabel(for: item.placement) == "未接続: メイン")
    }

    @Test func reconnectedDisplayRestoresTheFrame() {
        let item = DesktopItem.new(kind: .svgURL, placement: .sample(display: "EXT", anchor: .bottomRight, offsetX: 10, offsetY: 40, width: 400, height: 200))
        let model = AppModel(items: [item], persist: nil)
        model.setDisplays([])
        model.setDisplays([external])
        #expect(model.items[0].placement.offsetX == 10)
        #expect(model.frame(for: model.items[0]) == DisplayRect(x: 2950, y: 40, width: 400, height: 200))
    }

    @Test func renamedDisplayUpdatesTheStoredName() {
        let item = DesktopItem.new(kind: .command, placement: .sample(display: "main"))
        let model = AppModel(items: [item], persist: nil)
        model.setDisplays([main])
        #expect(model.items[0].placement.displayUUID == "MAIN")
        #expect(model.items[0].placement.displayName == "メイン")
    }

    @Test func addedItemIsSelectedAndPlacedOnTheFirstDisplay() {
        let model = AppModel(items: [], persist: nil)
        model.setDisplays([main, external])
        let item = model.addItem(kind: .localHTML)
        #expect(model.selectedItemID == item.id)
        #expect(item.placement.displayUUID == "MAIN")
        #expect(item.placement.width == 640)
        #expect(item.name == "ローカルHTML")
    }

    @Test func deletingSelectsTheNextItem() {
        let first = DesktopItem.new(kind: .command, placement: .sample())
        let second = DesktopItem.new(kind: .command, placement: .sample())
        let model = AppModel(items: [first, second], persist: nil)
        model.selectedItemID = first.id
        model.requestDeletion(of: first.id)
        #expect(model.pendingDeletion == first)
        model.delete(id: first.id)
        #expect(model.items == [second])
        #expect(model.selectedItemID == second.id)
        #expect(model.pendingDeletion == nil)
    }

    @Test func committedFrameMovesTheItemToTheDisplayUnderItsCenter() {
        let item = DesktopItem.new(kind: .command, placement: .sample(display: "MAIN", anchor: .topLeft))
        let model = AppModel(items: [item], persist: nil)
        model.setDisplays([main, external])
        model.commitFrame(DisplayRect(x: 1500, y: 900, width: 200, height: 80), for: item.id)
        let placement = model.items[0].placement
        #expect(placement.displayUUID == "EXT")
        #expect(placement.anchor == .topLeft)
        #expect(placement.offsetX == 60)
        #expect(placement.offsetY == 100)
    }

    @Test func changesAreSavedAfterAShortDelay() async throws {
        let saved = SavedItems()
        let model = AppModel(items: [], persist: { saved.items = $0 })
        model.addItem(kind: .command)
        #expect(saved.items == nil)
        try await Task.sleep(for: .milliseconds(600))
        #expect(saved.items?.count == 1)
    }
}

@MainActor
private final class SavedItems {
    var items: [DesktopItem]?
}
