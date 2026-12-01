import Foundation
import Testing
@testable import Sumika

struct LayoutTests {
    private let builtIn = DisplayRect(x: 0, y: 0, width: 1440, height: 900)

    @Test func centerAndTopLeftFrames() {
        let center = Placement(
            displayUUID: "display",
            displayName: "メイン",
            anchor: .center,
            offsetX: 0,
            offsetY: 40,
            width: 300,
            height: 100
        )
        let topLeft = Placement(
            displayUUID: "display",
            displayName: "メイン",
            anchor: .topLeft,
            offsetX: 20,
            offsetY: 50,
            width: 400,
            height: 200
        )
        expectRect(PlacementMath.frame(for: center, on: builtIn), DisplayRect(x: 570, y: 360, width: 300, height: 100))
        expectRect(PlacementMath.frame(for: topLeft, on: builtIn), DisplayRect(x: 20, y: 650, width: 400, height: 200))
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
            anchor: .bottomRight,
            offsetX: 10,
            offsetY: 40,
            width: 400,
            height: 200
        )
        expectRect(
            PlacementMath.frame(for: placement, on: DisplayRect(x: 1440, y: 0, width: 1920, height: 1080)),
            DisplayRect(x: 2950, y: 40, width: 400, height: 200)
        )
        expectRect(
            PlacementMath.frame(for: placement, on: DisplayRect(x: 0, y: 0, width: 1920, height: 1080)),
            DisplayRect(x: 1510, y: 40, width: 400, height: 200)
        )
    }

    @Test func missingDisplayKeepsPlacementAndHidesItem() {
        let connected = sampleItem(
            name: "時計",
            kind: .command,
            placement: Placement(
                displayUUID: "built-in",
                displayName: "メイン",
                anchor: .center,
                offsetX: 0,
                offsetY: 0,
                width: 200,
                height: 80
            )
        )
        let waiting = sampleItem(
            name: "画像",
            kind: .svgURL,
            placement: Placement(
                displayUUID: "EXT",
                displayName: "外付け",
                anchor: .bottomRight,
                offsetX: 10,
                offsetY: 40,
                width: 400,
                height: 200
            )
        )
        let result = DisplayLayout.layout(
            items: [connected, waiting],
            displays: [
                DisplaySnapshot(uuid: "built-in", name: "メイン", frame: builtIn)
            ]
        )
        #expect(result.items == [connected, waiting])
        #expect(result.frames[connected.id] != nil)
        #expect(result.frames[waiting.id] == nil)
    }

    @Test func reconnectRestoresFrameWithoutChangingOffsets() {
        let uuid = "174E4335-45F9-44DA-8CAE-2E4DD2308F13"
        let placement = Placement(
            displayUUID: uuid,
            displayName: "外付けディスプレイ",
            anchor: .bottomRight,
            offsetX: 10,
            offsetY: 40,
            width: 400,
            height: 200
        )
        let item = DesktopItem(
            id: UUID(),
            name: "画像",
            enabled: true,
            order: 0,
            kind: .svgURL,
            placement: placement,
            remoteURL: "https://example.invalid/image.svg",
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
                    frame: DisplayRect(x: 0, y: 0, width: 1920, height: 1080)
                )
            ]
        )
        #expect(restored.items.first?.placement == placement)
        expectRect(restored.frames[item.id]!, DisplayRect(x: 1510, y: 40, width: 400, height: 200))
    }

    @Test func renamedDisplayUpdatesStoredName() {
        let item = sampleItem(
            name: "時計",
            kind: .command,
            placement: Placement(
                displayUUID: "built-in",
                displayName: "古い名前",
                anchor: .center,
                offsetX: 0,
                offsetY: 0,
                width: 200,
                height: 80
            )
        )
        let result = DisplayLayout.layout(
            items: [item],
            displays: [DisplaySnapshot(uuid: "BUILT-IN", name: "メイン", frame: builtIn)]
        )
        #expect(result.items[0].placement.displayUUID == "BUILT-IN")
        #expect(result.items[0].placement.displayName == "メイン")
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
