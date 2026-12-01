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

/// 画面上の基準点。オフセットのプラスは、その基準から画面の内側へ入る向き。
/// 左右の中央列では右が正。上辺では下が正、下辺では上が正。
/// 左と右の基準では上が正。画面の中央では下が正。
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

    /// 保存値に掛けると、右が正の画面座標になる。
    var inwardHorizontalSign: Double {
        switch self {
        case .topRight, .right, .bottomRight:
            -1
        default:
            1
        }
    }

    /// 保存値に掛けると、上が正の画面座標になる。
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
    /// 未接続のディスプレイを CGDirectDisplayID で待っているときだけ入る。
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
    /// 秒。nil または 0 以下は、表示時に一度だけ読み込む。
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
