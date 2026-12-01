import Foundation
import Testing
@testable import Sumika

struct ItemStoreTests {
    private let store = ItemStore(
        fileURL: FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString)
            .appending(path: "items.json")
    )

    @Test func everyKindRoundTrips() throws {
        let items = ItemKind.allCases.map { DesktopItem.new(kind: $0, placement: .sample()) }
        try store.save(items)
        #expect(try store.load() == items)
    }

    @Test func savedFileNamesTheKindAndKeepsTheContentApart() throws {
        var item = DesktopItem.new(kind: .command, placement: .sample())
        item.content = .command(CommandContent(
            command: "date",
            font: FontSetting(name: "Menlo-Regular", size: 18),
            color: HexColor(red: 0x12, green: 0xAB, blue: 0xFF),
            alignment: .center
        ))
        try store.save([item])
        let json = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: store.fileURL)) as? [String: Any])
        #expect(json["version"] as? Int == ItemStore.currentVersion)
        let saved = try #require((json["items"] as? [[String: Any]])?.first)
        #expect(saved["kind"] as? String == "command")
        let content = try #require(saved["content"] as? [String: Any])
        #expect(content["color"] as? String == "#12ABFF")
        #expect(content["alignment"] as? String == "center")
    }

    @Test func missingFileStartsEmpty() throws {
        #expect(try store.loadOrCreate() == StoreLoad(items: [], notice: nil))
        #expect(try store.load().isEmpty)
    }

    @Test func unreadableFileIsKeptBesideAnEmptyStore() throws {
        let directory = store.fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let original = Data("not json".utf8)
        try original.write(to: store.fileURL)
        let loaded = try store.loadOrCreate()
        #expect(loaded.items.isEmpty)
        #expect(loaded.notice?.contains("残し") == true)
        let backups = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("items-") }
        #expect(backups.count == 1)
        #expect(try Data(contentsOf: backups[0]) == original)
        #expect(try store.load().isEmpty)
    }

    @Test func otherVersionsAreRejected() throws {
        try FileManager.default.createDirectory(at: store.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"version":2,"items":[]}"#.utf8).write(to: store.fileURL)
        #expect(throws: ItemStoreError.unsupportedVersion(2)) {
            try store.load()
        }
    }
}
