import Foundation

struct Placement: Codable, Equatable, Sendable {
    var displayUUID: String
    var displayName: String
    var anchor: ScreenAnchor
    var offsetX: Double
    var offsetY: Double
    var width: Double
    var height: Double
}

enum ScreenAnchor: String, Codable, CaseIterable, Identifiable, Sendable {
    case topLeft
    case top
    case topRight
    case left
    case center
    case right
    case bottomLeft
    case bottom
    case bottomRight

    static let grid: [[ScreenAnchor]] = [
        [.topLeft, .top, .topRight],
        [.left, .center, .right],
        [.bottomLeft, .bottom, .bottomRight],
    ]

    var id: Self { self }

    var title: String {
        switch self {
        case .topLeft: "左上"
        case .top: "上"
        case .topRight: "右上"
        case .left: "左"
        case .center: "中央"
        case .right: "右"
        case .bottomLeft: "左下"
        case .bottom: "下"
        case .bottomRight: "右下"
        }
    }

    var inwardHorizontalSign: Double {
        switch self {
        case .topRight, .right, .bottomRight: -1
        default: 1
        }
    }

    var inwardVerticalSign: Double {
        switch self {
        case .topLeft, .top, .topRight, .center: -1
        default: 1
        }
    }

    var horizontalOffsetTitle: String {
        inwardHorizontalSign < 0 ? "左へ" : "右へ"
    }

    var verticalOffsetTitle: String {
        inwardVerticalSign < 0 ? "下へ" : "上へ"
    }
}
