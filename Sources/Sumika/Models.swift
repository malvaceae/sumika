import Foundation

enum ItemKind: String, Codable, Equatable {
    case command
    case localHTML
    case commandHTML
    case svgURL
}

enum TextAlignmentSetting: String, Codable, Equatable {
    case left
    case center
    case right
}

enum ScreenAnchor: String, Codable, Equatable, CaseIterable {
    case topLeft
    case top
    case topRight
    case left
    case center
    case right
    case bottomLeft
    case bottom
    case bottomRight

    var inwardHorizontalSign: Double {
        switch self {
        case .topRight, .right, .bottomRight:
            -1
        default:
            1
        }
    }

    var inwardVerticalSign: Double {
        switch self {
        case .topLeft, .top, .topRight, .center:
            -1
        default:
            1
        }
    }

    var horizontalOffsetTitle: String {
        inwardHorizontalSign < 0 ? "左へ" : "右へ"
    }

    var verticalOffsetTitle: String {
        inwardVerticalSign < 0 ? "下へ" : "上へ"
    }
}

struct DisplayPoint: Equatable {
    var x: Double
    var y: Double
}

struct DisplayRect: Equatable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    var midX: Double { x + width / 2 }
    var midY: Double { y + height / 2 }
    var maxX: Double { x + width }
    var maxY: Double { y + height }

    func contains(_ point: DisplayPoint) -> Bool {
        point.x >= x && point.x < maxX && point.y >= y && point.y < maxY
    }
}

struct DisplaySnapshot: Equatable {
    var uuid: String
    var name: String
    var cgDirectDisplayID: UInt32
    var frame: DisplayRect
}

struct Placement: Codable, Equatable {
    var displayUUID: String
    var displayName: String
    var legacyDisplayID: UInt32?
    var anchor: ScreenAnchor
    var offsetX: Double
    var offsetY: Double
    var width: Double
    var height: Double
}

struct DesktopItem: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
    var enabled: Bool
    var order: Int
    var kind: ItemKind
    var placement: Placement
    var refreshInterval: Double?
    var command: String?
    var fontName: String?
    var fontSize: Double?
    var textColorHex: String?
    var textAlignment: TextAlignmentSetting?
    var htmlPath: String?
    var remoteURL: String?
    var zoom: Double?
}

enum DisplayIdentity {
    static func pending(cgDisplayID: UInt32) -> String {
        "pending:\(cgDisplayID)"
    }

    static func isPending(_ uuid: String) -> Bool {
        uuid.hasPrefix("pending:")
    }
}
