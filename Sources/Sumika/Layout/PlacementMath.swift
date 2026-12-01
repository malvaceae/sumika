import Foundation

enum PlacementMath {
    static func anchorPoint(_ anchor: ScreenAnchor, in rect: DisplayRect) -> DisplayPoint {
        switch anchor {
        case .topLeft: DisplayPoint(x: rect.x, y: rect.maxY)
        case .top: DisplayPoint(x: rect.midX, y: rect.maxY)
        case .topRight: DisplayPoint(x: rect.maxX, y: rect.maxY)
        case .left: DisplayPoint(x: rect.x, y: rect.midY)
        case .center: DisplayPoint(x: rect.midX, y: rect.midY)
        case .right: DisplayPoint(x: rect.maxX, y: rect.midY)
        case .bottomLeft: DisplayPoint(x: rect.x, y: rect.y)
        case .bottom: DisplayPoint(x: rect.midX, y: rect.y)
        case .bottomRight: DisplayPoint(x: rect.maxX, y: rect.y)
        }
    }

    static func frame(for placement: Placement, on screen: DisplayRect) -> DisplayRect {
        let anchor = placement.anchor
        let screenPoint = anchorPoint(anchor, in: screen)
        let windowPoint = DisplayPoint(
            x: screenPoint.x + placement.offsetX * anchor.inwardHorizontalSign,
            y: screenPoint.y + placement.offsetY * anchor.inwardVerticalSign
        )
        let unit = anchorPoint(anchor, in: DisplayRect(x: 0, y: 0, width: 1, height: 1))
        return DisplayRect(
            x: windowPoint.x - placement.width * unit.x,
            y: windowPoint.y - placement.height * unit.y,
            width: placement.width,
            height: placement.height
        )
    }

    static func placement(fitting frame: DisplayRect, anchor: ScreenAnchor, on display: DisplaySnapshot) -> Placement {
        let screenPoint = anchorPoint(anchor, in: display.frame)
        let windowPoint = anchorPoint(anchor, in: frame)
        return Placement(
            displayUUID: display.uuid,
            displayName: display.name,
            anchor: anchor,
            offsetX: (windowPoint.x - screenPoint.x) * anchor.inwardHorizontalSign,
            offsetY: (windowPoint.y - screenPoint.y) * anchor.inwardVerticalSign,
            width: frame.width,
            height: frame.height
        )
    }
}

enum DisplayLayout {
    static func display(for placement: Placement, in displays: [DisplaySnapshot]) -> DisplaySnapshot? {
        displays.first { $0.matches(placement.displayUUID) }
    }

    static func frame(for placement: Placement, in displays: [DisplaySnapshot]) -> DisplayRect? {
        display(for: placement, in: displays).map { PlacementMath.frame(for: placement, on: $0.frame) }
    }

    static func refreshingDisplayNames(of items: [DesktopItem], displays: [DisplaySnapshot]) -> [DesktopItem] {
        items.map { item in
            guard let display = display(for: item.placement, in: displays) else { return item }
            var item = item
            item.placement.displayUUID = display.uuid
            item.placement.displayName = display.name
            return item
        }
    }
}
