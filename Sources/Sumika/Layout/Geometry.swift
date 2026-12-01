import Foundation

struct DisplayPoint: Equatable, Sendable {
    var x: Double
    var y: Double
}

struct DisplayRect: Equatable, Sendable {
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

struct DisplaySnapshot: Identifiable, Equatable, Sendable {
    var uuid: String
    var name: String
    var frame: DisplayRect

    var id: String { uuid }

    func matches(_ displayUUID: String) -> Bool {
        uuid.caseInsensitiveCompare(displayUUID) == .orderedSame
    }
}
