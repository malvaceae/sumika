import Foundation

enum PlacementMath {
    static func anchorPoint(_ anchor: ScreenAnchor, in rect: DisplayRect) -> DisplayPoint {
        switch anchor {
        case .topLeft:
            return DisplayPoint(x: rect.x, y: rect.maxY)
        case .top:
            return DisplayPoint(x: rect.midX, y: rect.maxY)
        case .topRight:
            return DisplayPoint(x: rect.maxX, y: rect.maxY)
        case .left:
            return DisplayPoint(x: rect.x, y: rect.midY)
        case .center:
            return DisplayPoint(x: rect.midX, y: rect.midY)
        case .right:
            return DisplayPoint(x: rect.maxX, y: rect.midY)
        case .bottomLeft:
            return DisplayPoint(x: rect.x, y: rect.y)
        case .bottom:
            return DisplayPoint(x: rect.midX, y: rect.y)
        case .bottomRight:
            return DisplayPoint(x: rect.maxX, y: rect.y)
        }
    }

    static func frame(for placement: Placement, on screen: DisplayRect) -> DisplayRect {
        let screenPoint = anchorPoint(placement.anchor, in: screen)
        let windowPoint = DisplayPoint(
            x: screenPoint.x + placement.offsetX * placement.anchor.inwardHorizontalSign,
            y: screenPoint.y + placement.offsetY * placement.anchor.inwardVerticalSign
        )
        let width = placement.width
        let height = placement.height
        let origin: DisplayPoint
        switch placement.anchor {
        case .topLeft:
            origin = DisplayPoint(x: windowPoint.x, y: windowPoint.y - height)
        case .top:
            origin = DisplayPoint(x: windowPoint.x - width / 2, y: windowPoint.y - height)
        case .topRight:
            origin = DisplayPoint(x: windowPoint.x - width, y: windowPoint.y - height)
        case .left:
            origin = DisplayPoint(x: windowPoint.x, y: windowPoint.y - height / 2)
        case .center:
            origin = DisplayPoint(x: windowPoint.x - width / 2, y: windowPoint.y - height / 2)
        case .right:
            origin = DisplayPoint(x: windowPoint.x - width, y: windowPoint.y - height / 2)
        case .bottomLeft:
            origin = windowPoint
        case .bottom:
            origin = DisplayPoint(x: windowPoint.x - width / 2, y: windowPoint.y)
        case .bottomRight:
            origin = DisplayPoint(x: windowPoint.x - width, y: windowPoint.y)
        }
        return DisplayRect(x: origin.x, y: origin.y, width: width, height: height)
    }

    static func placement(
        fitting frame: DisplayRect,
        anchor: ScreenAnchor,
        on screen: DisplayRect,
        displayUUID: String,
        displayName: String
    ) -> Placement {
        let screenPoint = anchorPoint(anchor, in: screen)
        let windowPoint = anchorPoint(anchor, in: frame)
        return Placement(
            displayUUID: displayUUID,
            displayName: displayName,
            anchor: anchor,
            offsetX: (windowPoint.x - screenPoint.x) * anchor.inwardHorizontalSign,
            offsetY: (windowPoint.y - screenPoint.y) * anchor.inwardVerticalSign,
            width: frame.width,
            height: frame.height
        )
    }
}

struct LayoutResult: Equatable {
    var items: [DesktopItem]
    var frames: [UUID: DisplayRect]
}

enum DisplayLayout {
    static func layout(items: [DesktopItem], displays: [DisplaySnapshot]) -> LayoutResult {
        var output: [DesktopItem] = []
        var frames: [UUID: DisplayRect] = [:]
        for var item in items {
            if let display = match(item.placement, displays: displays) {
                if !sameDisplay(item.placement, display) {
                    item.placement.displayUUID = display.uuid
                    item.placement.displayName = display.name
                }
                frames[item.id] = PlacementMath.frame(for: item.placement, on: display.frame)
            }
            output.append(item)
        }
        return LayoutResult(items: output, frames: frames)
    }

    private static func match(_ placement: Placement, displays: [DisplaySnapshot]) -> DisplaySnapshot? {
        displays.first { $0.uuid.compare(placement.displayUUID, options: .caseInsensitive) == .orderedSame }
    }

    private static func sameDisplay(_ placement: Placement, _ display: DisplaySnapshot) -> Bool {
        placement.displayUUID.compare(display.uuid, options: .caseInsensitive) == .orderedSame
            && placement.displayName == display.name
    }
}
