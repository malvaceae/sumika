import Foundation

struct ItemStore: Sendable {
    static let currentVersion = 1

    var fileURL: URL

    static var standard: ItemStore {
        let support = URL.applicationSupportDirectory.appending(path: "Sumika", directoryHint: .isDirectory)
        return ItemStore(fileURL: support.appending(path: "items.json"))
    }

    func load() throws -> [DesktopItem] {
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        let version = try decoder.decode(VersionHeader.self, from: data).version
        guard version == Self.currentVersion else {
            throw ItemStoreError.unsupportedVersion(version)
        }
        return try decoder.decode(Document.self, from: data).items
    }

    func save(_ items: [DesktopItem]) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(Document(version: Self.currentVersion, items: items))
        try data.write(to: fileURL, options: .atomic)
    }

    func loadOrCreate() throws -> StoreLoad {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            try save([])
            return StoreLoad(items: [], notice: nil)
        }
        do {
            return StoreLoad(items: try load(), notice: nil)
        } catch {
            let backup = try quarantine()
            let reason = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            do {
                try save([])
            } catch {
                return StoreLoad(
                    items: [],
                    notice: "設定ファイルを\(backup.path)に退避しましたが、新しい設定ファイルを書けませんでした。\(error.localizedDescription)"
                )
            }
            return StoreLoad(
                items: [],
                notice: "設定ファイルを読めませんでした (\(reason))。元のファイルは\(backup.path)に残し、項目なしで起動します。"
            )
        }
    }

    private func quarantine() throws -> URL {
        let directory = fileURL.deletingLastPathComponent()
        let stamp = Date.now.formatted(.verbatim(
            "\(year: .defaultDigits)\(month: .twoDigits)\(day: .twoDigits)-\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)",
            locale: Locale(identifier: "en_US_POSIX"),
            timeZone: .current,
            calendar: Calendar(identifier: .gregorian)
        ))
        var destination = directory.appending(path: "items-\(stamp).json")
        var suffix = 2
        while FileManager.default.fileExists(atPath: destination.path) {
            destination = directory.appending(path: "items-\(stamp)-\(suffix).json")
            suffix += 1
        }
        try FileManager.default.moveItem(at: fileURL, to: destination)
        return destination
    }

    private struct VersionHeader: Decodable {
        var version: Int
    }

    private struct Document: Codable {
        var version: Int
        var items: [DesktopItem]
    }
}

struct StoreLoad: Equatable {
    var items: [DesktopItem]
    var notice: String?
}

enum ItemStoreError: LocalizedError, Equatable {
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .unsupportedVersion(let version):
            "バージョン\(version)には対応していません"
        }
    }
}
