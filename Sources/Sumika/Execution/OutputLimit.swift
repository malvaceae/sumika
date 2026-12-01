import Foundation

enum OutputLimit {
    static let characters = 65_536
    static let bytes = characters * 4
    static let errorBytes = 16 * 1024
    static let truncationNotice = "… (表示を切り詰めました)"

    static func apply(to text: String, truncated: Bool) -> String {
        guard truncated || text.count > characters else { return text }
        return String(text.prefix(characters)) + "\n" + truncationNotice
    }
}

struct BoundedData: Sendable {
    let limit: Int
    private(set) var data = Data()
    private(set) var isTruncated = false

    init(limit: Int) {
        self.limit = limit
    }

    mutating func append<Bytes: Collection>(_ bytes: Bytes) where Bytes.Element == UInt8 {
        guard !bytes.isEmpty else { return }
        let room = limit - data.count
        if bytes.count > room {
            data.append(contentsOf: bytes.prefix(max(room, 0)))
            isTruncated = true
        } else {
            data.append(contentsOf: bytes)
        }
    }
}
