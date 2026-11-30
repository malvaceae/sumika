import Foundation
import Testing
@testable import Sumika

struct LayoutTests {
    private let builtIn = DisplayRect(x: 0, y: 0, width: 1440, height: 900)

    @Test func centerAndTopLeftFrames() {
        let center = Placement(
            displayUUID: "display",
            displayName: "メイン",
            legacyDisplayID: nil,
            anchor: .center,
            offsetX: 0,
            offsetY: 30,
            width: 320,
            height: 150
        )
        let topLeft = Placement(
            displayUUID: "display",
            displayName: "メイン",
            legacyDisplayID: nil,
            anchor: .topLeft,
            offsetX: -15,
            offsetY: -30,
            width: 640,
            height: 300
        )
        expectRect(PlacementMath.frame(for: center, on: builtIn), DisplayRect(x: 560, y: 405, width: 320, height: 150))
        expectRect(PlacementMath.frame(for: topLeft, on: builtIn), DisplayRect(x: -15, y: 570, width: 640, height: 300))
    }

    @Test func placementRoundTrip() {
        let screen = DisplayRect(x: 1440, y: -100, width: 1920, height: 1080)
        let frame = DisplayRect(x: 1500, y: 40, width: 300, height: 120)
        let placement = PlacementMath.placement(
            fitting: frame,
            anchor: .bottomRight,
            on: screen,
            displayUUID: "ABC",
            displayName: "外部"
        )
        expectRect(PlacementMath.frame(for: placement, on: screen), frame)
    }

    @Test func bottomRightSticksToCornerWhenOriginChanges() {
        let placement = Placement(
            displayUUID: "EXT",
            displayName: "外部",
            legacyDisplayID: nil,
            anchor: .bottomRight,
            offsetX: -5,
            offsetY: 70,
            width: 400,
            height: 200
        )
        expectRect(
            PlacementMath.frame(for: placement, on: DisplayRect(x: 1440, y: 0, width: 1920, height: 1080)),
            DisplayRect(x: 2955, y: 70, width: 400, height: 200)
        )
        expectRect(
            PlacementMath.frame(for: placement, on: DisplayRect(x: 0, y: 0, width: 1920, height: 1080)),
            DisplayRect(x: 1515, y: 70, width: 400, height: 200)
        )
    }

    @Test func missingDisplayKeepsPlacementAndHidesItem() {
        let connected = sampleItem(
            name: "時計",
            kind: .command,
            placement: Placement(
                displayUUID: "built-in",
                displayName: "メイン",
                legacyDisplayID: nil,
                anchor: .center,
                offsetX: 0,
                offsetY: 0,
                width: 200,
                height: 80
            )
        )
        let waiting = sampleItem(
            name: "ロゴ",
            kind: .svgURL,
            placement: Placement(
                displayUUID: "pending:9",
                displayName: "外付け",
                legacyDisplayID: 9,
                anchor: .bottomRight,
                offsetX: -5,
                offsetY: 70,
                width: 400,
                height: 200
            )
        )
        let result = DisplayLayout.layout(
            items: [connected, waiting],
            displays: [
                DisplaySnapshot(uuid: "built-in", name: "メイン", cgDirectDisplayID: 1, frame: builtIn)
            ]
        )
        #expect(result.items == [connected, waiting])
        #expect(result.frames[connected.id] != nil)
        #expect(result.frames[waiting.id] == nil)
        #expect(result.items[1].placement.displayUUID == "pending:9")
        #expect(result.items[1].placement.legacyDisplayID == 9)
    }

    @Test func reconnectRestoresFrameWithoutChangingOffsets() {
        let uuid = "174E4335-45F9-44DA-8CAE-2E4DD2308F13"
        let placement = Placement(
            displayUUID: uuid,
            displayName: "外付けディスプレイ",
            legacyDisplayID: nil,
            anchor: .bottomRight,
            offsetX: -5,
            offsetY: 70,
            width: 400,
            height: 200
        )
        let item = DesktopItem(
            id: UUID(),
            name: "ロゴ",
            enabled: true,
            order: 0,
            kind: .svgURL,
            placement: placement,
            remoteURL: "https://example.invalid/logo.svg",
            zoom: 0.5
        )
        let disconnected = DisplayLayout.layout(items: [item], displays: [])
        #expect(disconnected.items == [item])
        #expect(disconnected.frames.isEmpty)

        let restored = DisplayLayout.layout(
            items: disconnected.items,
            displays: [
                DisplaySnapshot(
                    uuid: uuid,
                    name: "外付けディスプレイ",
                    cgDirectDisplayID: 8,
                    frame: DisplayRect(x: 0, y: 0, width: 1920, height: 1080)
                )
            ]
        )
        #expect(restored.items.first?.placement == placement)
        expectRect(restored.frames[item.id]!, DisplayRect(x: 1515, y: 70, width: 400, height: 200))
    }

    @Test func pendingDisplayAdoptsUUIDWhenLegacyIDReturns() {
        let placement = Placement(
            displayUUID: "pending:4",
            displayName: "外付け",
            legacyDisplayID: 4,
            anchor: .bottomRight,
            offsetX: -5,
            offsetY: 70,
            width: 400,
            height: 200
        )
        let item = sampleItem(name: "ロゴ", kind: .svgURL, placement: placement)
        let result = DisplayLayout.layout(
            items: [item],
            displays: [
                DisplaySnapshot(
                    uuid: "NEW-UUID",
                    name: "戻ったディスプレイ",
                    cgDirectDisplayID: 4,
                    frame: DisplayRect(x: 100, y: 0, width: 1920, height: 1080)
                )
            ]
        )
        let updated = result.items[0]
        #expect(updated.placement.displayUUID == "NEW-UUID")
        #expect(updated.placement.displayName == "戻ったディスプレイ")
        #expect(updated.placement.legacyDisplayID == nil)
        #expect(updated.placement.anchor == .bottomRight)
        #expect(updated.placement.offsetY == 70)
        #expect(result.frames[item.id] != nil)
    }

    private func sampleItem(name: String, kind: ItemKind, placement: Placement) -> DesktopItem {
        DesktopItem(
            id: UUID(),
            name: name,
            enabled: true,
            order: 0,
            kind: kind,
            placement: placement
        )
    }

    private func expectRect(_ actual: DisplayRect, _ expected: DisplayRect) {
        #expect(abs(actual.x - expected.x) < 0.001)
        #expect(abs(actual.y - expected.y) < 0.001)
        #expect(abs(actual.width - expected.width) < 0.001)
        #expect(abs(actual.height - expected.height) < 0.001)
    }
}
