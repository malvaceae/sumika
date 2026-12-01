import Foundation

struct ItemDocument: Codable, Equatable {
    var version: Int
    var items: [DesktopItem]
}

struct StoreLoad: Equatable {
    var items: [DesktopItem]
    /// 読めないファイルを別名で残し、空の設定で起動したときに入る。
    var notice: String?
}

struct ItemStore {
    var fileURL: URL

    func load() throws -> [DesktopItem] {
        let data = try Data(contentsOf: fileURL)
        let document = try Self.decoder.decode(ItemDocument.self, from: data)
        switch document.version {
        case 3:
            return document.items
        case 2:
            let items = document.items.map(PlacementMath.migrateVersion2)
            try save(items)
            return items
        case 1:
            let items = document.items
                .map(PlacementMath.migrateVersion1)
                .map(PlacementMath.migrateVersion2)
            try save(items)
            return items
        default:
            throw ItemStoreError.unsupportedVersion(document.version)
        }
    }

    func save(_ items: [DesktopItem]) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let document = ItemDocument(version: 3, items: items)
        let data = try Self.encoder.encode(document)
        try data.write(to: fileURL, options: .atomic)
    }

    func loadOrCreate() throws -> StoreLoad {
        if !FileManager.default.fileExists(atPath: fileURL.path) {
            let items: [DesktopItem] = []
            try save(items)
            return StoreLoad(items: items, notice: nil)
        }
        do {
            return StoreLoad(items: try load(), notice: nil)
        } catch {
            let backup = try quarantine()
            let reason = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            let items: [DesktopItem] = []
            do {
                try save(items)
            } catch {
                return StoreLoad(
                    items: items,
                    notice: "設定ファイルを \(backup.path) に退避しましたが、新しい設定ファイルを書けませんでした。\(error.localizedDescription)"
                )
            }
            return StoreLoad(
                items: items,
                notice: "設定ファイルを読めませんでした（\(reason)）。元のファイルは \(backup.path) に残し、項目なしで起動します。"
            )
        }
    }

    private func quarantine() throws -> URL {
        let directory = fileURL.deletingLastPathComponent()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        var name = "items-\(formatter.string(from: Date())).json"
        var destination = directory.appendingPathComponent(name)
        var suffix = 2
        while FileManager.default.fileExists(atPath: destination.path) {
            name = "items-\(formatter.string(from: Date()))-\(suffix).json"
            destination = directory.appendingPathComponent(name)
            suffix += 1
        }
        try FileManager.default.moveItem(at: fileURL, to: destination)
        return destination
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    private static let decoder = JSONDecoder()
}

enum ItemStoreError: Error, Equatable, LocalizedError {
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .unsupportedVersion(let version):
            return "バージョン \(version) には対応していません"
        }
    }
}
