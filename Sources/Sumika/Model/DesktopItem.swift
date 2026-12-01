import Foundation

struct DesktopItem: Identifiable, Equatable, Sendable {
    static let minimumRefreshInterval: TimeInterval = 1

    var id: UUID
    var name: String
    var isVisible: Bool
    var refreshInterval: TimeInterval?
    var placement: Placement
    var content: ItemContent

    var kind: ItemKind { content.kind }

    var effectiveRefreshInterval: TimeInterval? {
        guard let refreshInterval, refreshInterval > 0 else { return nil }
        return max(refreshInterval, Self.minimumRefreshInterval)
    }

    var refreshSource: RefreshSource {
        RefreshSource(content: content.source, interval: effectiveRefreshInterval)
    }

    static func new(kind: ItemKind, placement: Placement) -> DesktopItem {
        DesktopItem(
            id: UUID(),
            name: kind.title,
            isVisible: true,
            refreshInterval: kind.initialRefreshInterval,
            placement: placement,
            content: .initial(for: kind)
        )
    }
}

struct RefreshSource: Equatable, Sendable {
    var content: String
    var interval: TimeInterval?
}

enum ItemKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case command
    case localHTML
    case htmlCommand
    case svgURL

    var id: Self { self }

    var title: String {
        switch self {
        case .command: "コマンド"
        case .localHTML: "ローカルHTML"
        case .htmlCommand: "HTMLコマンド"
        case .svgURL: "SVG URL"
        }
    }

    var symbolName: String {
        switch self {
        case .command: "terminal"
        case .localHTML: "doc.richtext"
        case .htmlCommand: "chevron.left.forwardslash.chevron.right"
        case .svgURL: "photo"
        }
    }

    var initialSize: (width: Double, height: Double) {
        switch self {
        case .command: (280, 120)
        case .localHTML: (640, 300)
        case .htmlCommand: (280, 160)
        case .svgURL: (280, 120)
        }
    }

    var initialRefreshInterval: TimeInterval? {
        switch self {
        case .command, .localHTML, .htmlCommand: 60
        case .svgURL: nil
        }
    }
}

enum ItemContent: Equatable, Sendable {
    case command(CommandContent)
    case localHTML(LocalHTMLContent)
    case htmlCommand(HTMLCommandContent)
    case svgURL(SVGURLContent)

    var kind: ItemKind {
        switch self {
        case .command: .command
        case .localHTML: .localHTML
        case .htmlCommand: .htmlCommand
        case .svgURL: .svgURL
        }
    }

    var source: String {
        switch self {
        case .command(let content): content.command
        case .localHTML(let content): content.path
        case .htmlCommand(let content): content.command
        case .svgURL(let content): content.url
        }
    }

    var zoom: Double? {
        switch self {
        case .command: nil
        case .localHTML(let content): content.zoom
        case .htmlCommand(let content): content.zoom
        case .svgURL(let content): content.zoom
        }
    }

    static func initial(for kind: ItemKind) -> ItemContent {
        switch kind {
        case .command:
            .command(CommandContent(
                command: "date '+%H:%M'",
                font: FontSetting(name: nil, size: 24),
                color: .white,
                alignment: .left
            ))
        case .localHTML:
            .localHTML(LocalHTMLContent(path: "", zoom: 1))
        case .htmlCommand:
            .htmlCommand(HTMLCommandContent(command: "", zoom: 1))
        case .svgURL:
            .svgURL(SVGURLContent(url: "", zoom: 1))
        }
    }
}

struct CommandContent: Codable, Equatable, Sendable {
    var command: String
    var font: FontSetting
    var color: HexColor
    var alignment: TextAlignmentSetting
}

struct LocalHTMLContent: Codable, Equatable, Sendable {
    var path: String
    var zoom: Double

    func fileURL() throws -> URL {
        let path = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { throw ItemContentError.missingFile }
        let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            throw ItemContentError.fileNotFound
        }
        return url
    }
}

struct HTMLCommandContent: Codable, Equatable, Sendable {
    var command: String
    var zoom: Double
}

struct SVGURLContent: Codable, Equatable, Sendable {
    var url: String
    var zoom: Double

    func webURL() throws -> URL {
        let text = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            let url = URL(string: text),
            let scheme = url.scheme?.lowercased(),
            scheme == "http" || scheme == "https",
            let host = url.host(), !host.isEmpty
        else {
            throw ItemContentError.invalidURL
        }
        return url
    }
}

struct FontSetting: Codable, Equatable, Sendable {
    var name: String?
    var size: Double
}

enum TextAlignmentSetting: String, Codable, CaseIterable, Identifiable, Sendable {
    case left
    case center
    case right

    var id: Self { self }

    var title: String {
        switch self {
        case .left: "左"
        case .center: "中央"
        case .right: "右"
        }
    }

    var symbolName: String {
        switch self {
        case .left: "text.alignleft"
        case .center: "text.aligncenter"
        case .right: "text.alignright"
        }
    }
}

enum ItemContentError: LocalizedError, Equatable {
    case emptyCommand
    case missingFile
    case fileNotFound
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .emptyCommand: "コマンドが空です"
        case .missingFile: "ファイルが指定されていません"
        case .fileNotFound: "ファイルがありません"
        case .invalidURL: "httpまたはhttpsのURLを指定してください"
        }
    }
}

extension DesktopItem: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, name, isVisible, refreshInterval, placement, kind, content
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        isVisible = try container.decode(Bool.self, forKey: .isVisible)
        refreshInterval = try container.decodeIfPresent(TimeInterval.self, forKey: .refreshInterval)
        placement = try container.decode(Placement.self, forKey: .placement)
        switch try container.decode(ItemKind.self, forKey: .kind) {
        case .command:
            content = .command(try container.decode(CommandContent.self, forKey: .content))
        case .localHTML:
            content = .localHTML(try container.decode(LocalHTMLContent.self, forKey: .content))
        case .htmlCommand:
            content = .htmlCommand(try container.decode(HTMLCommandContent.self, forKey: .content))
        case .svgURL:
            content = .svgURL(try container.decode(SVGURLContent.self, forKey: .content))
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(isVisible, forKey: .isVisible)
        try container.encodeIfPresent(refreshInterval, forKey: .refreshInterval)
        try container.encode(placement, forKey: .placement)
        try container.encode(kind, forKey: .kind)
        switch content {
        case .command(let value): try container.encode(value, forKey: .content)
        case .localHTML(let value): try container.encode(value, forKey: .content)
        case .htmlCommand(let value): try container.encode(value, forKey: .content)
        case .svgURL(let value): try container.encode(value, forKey: .content)
        }
    }
}
