import Testing
@testable import Sumika

struct PlacementMathTests {
    private let screen = DisplayRect(x: 0, y: 0, width: 1440, height: 900)

    @Test func centerOffsetMovesDown() {
        let placement = Placement.sample(anchor: .center, offsetX: 0, offsetY: 40, width: 300, height: 100)
        #expect(PlacementMath.frame(for: placement, on: screen) == DisplayRect(x: 570, y: 360, width: 300, height: 100))
    }

    @Test func topLeftOffsetMovesInward() {
        let placement = Placement.sample(anchor: .topLeft, offsetX: 20, offsetY: 50, width: 400, height: 200)
        #expect(PlacementMath.frame(for: placement, on: screen) == DisplayRect(x: 20, y: 650, width: 400, height: 200))
    }

    @Test func bottomRightFollowsTheCornerWhenTheOriginChanges() {
        let placement = Placement.sample(anchor: .bottomRight, offsetX: 10, offsetY: 40, width: 400, height: 200)
        #expect(
            PlacementMath.frame(for: placement, on: DisplayRect(x: 1440, y: 0, width: 1920, height: 1080))
                == DisplayRect(x: 2950, y: 40, width: 400, height: 200)
        )
        #expect(
            PlacementMath.frame(for: placement, on: DisplayRect(x: 0, y: 0, width: 1920, height: 1080))
                == DisplayRect(x: 1510, y: 40, width: 400, height: 200)
        )
    }

    @Test(arguments: ScreenAnchor.allCases)
    func placementRoundTrips(anchor: ScreenAnchor) {
        let display = DisplaySnapshot(uuid: "EXT", name: "外部", frame: DisplayRect(x: 1440, y: -100, width: 1920, height: 1080))
        let frame = DisplayRect(x: 1500, y: 40, width: 300, height: 120)
        let placement = PlacementMath.placement(fitting: frame, anchor: anchor, on: display)
        #expect(placement.displayUUID == "EXT")
        #expect(PlacementMath.frame(for: placement, on: display.frame) == frame)
    }

    @Test func offsetTitlesFollowTheInwardDirection() {
        #expect(ScreenAnchor.topLeft.horizontalOffsetTitle == "右へ")
        #expect(ScreenAnchor.topLeft.verticalOffsetTitle == "下へ")
        #expect(ScreenAnchor.bottomRight.horizontalOffsetTitle == "左へ")
        #expect(ScreenAnchor.bottomRight.verticalOffsetTitle == "上へ")
        #expect(ScreenAnchor.center.horizontalOffsetTitle == "右へ")
        #expect(ScreenAnchor.center.verticalOffsetTitle == "下へ")
    }
}

extension Placement {
    static func sample(
        display: String = "MAIN",
        anchor: ScreenAnchor = .center,
        offsetX: Double = 0,
        offsetY: Double = 0,
        width: Double = 200,
        height: Double = 80
    ) -> Placement {
        Placement(
            displayUUID: display,
            displayName: "メイン",
            anchor: anchor,
            offsetX: offsetX,
            offsetY: offsetY,
            width: width,
            height: height
        )
    }
}
