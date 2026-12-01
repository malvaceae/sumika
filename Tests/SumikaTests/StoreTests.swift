import Foundation
import Testing
@testable import Sumika

struct StoreTests {
    @Test func roundTripKeepsDisconnectedDisplay() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
        let store = ItemStore(fileURL: url)
        let items = [sampleItem()]
        try store.save(items)
        #expect(try store.load() == items)
    }

    @Test func loadOrCreateStartsEmpty() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
        let store = ItemStore(fileURL: url)
        #expect(try store.loadOrCreate().items.isEmpty)
        #expect(try store.load().isEmpty)
    }

    @Test func loadOrCreateDoesNotReplaceExistingItems() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
        let store = ItemStore(fileURL: url)
        var items = [sampleItem()]
        items[0].name = "変更した項目"
        try store.save(items)
        let loaded = try store.loadOrCreate()
        #expect(loaded.notice == nil)
        #expect(loaded.items[0].name == "変更した項目")
    }

    private func sampleItem() -> DesktopItem {
        DesktopItem(
            id: UUID(),
            name: "項目",
            enabled: true,
            order: 0,
            kind: .command,
            placement: Placement(
                displayUUID: "pending:9",
                displayName: "外付け",
                legacyDisplayID: 9,
                anchor: .center,
                offsetX: 0,
                offsetY: 0,
                width: 200,
                height: 80
            ),
            command: "date"
        )
    }

    @Test func unreadableFileIsKeptBesideAnEmptyStore() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = Data("not json".utf8)
        try original.write(to: url)
        let loaded = try ItemStore(fileURL: url).loadOrCreate()
        #expect(loaded.items.isEmpty)
        #expect(loaded.notice?.contains("残し") == true)
        let backups = try FileManager.default.contentsOfDirectory(at: url.deletingLastPathComponent(), includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("items-") }
        #expect(backups.count == 1)
        #expect(try Data(contentsOf: backups[0]) == original)
        #expect(try Data(contentsOf: url).count > 0)
    }

    @Test func version1OffsetsTurnInwardAndSaveAsVersion2() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let id = "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"
        let original = """
        {"items":[{"command":"date","enabled":true,"id":"\(id)","kind":"command","name":"日付","order":0,"placement":{"anchor":"topLeft","displayName":"メイン","displayUUID":"built-in","height":30,"offsetX":0,"offsetY":-30,"width":320}}],"version":1}
        """
        try Data(original.utf8).write(to: url)
        let loaded = try ItemStore(fileURL: url).load()
        #expect(loaded[0].placement.offsetY == 30)
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        #expect(saved?["version"] as? Int == 3)
    }

    @Test func version2CenterOffsetTurnsDownward() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = """
        {"items":[{"enabled":true,"id":"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE","kind":"command","name":"時刻","order":0,"placement":{"anchor":"center","displayName":"メイン","displayUUID":"built-in","height":150,"offsetX":0,"offsetY":30,"width":320}}],"version":2}
        """
        try Data(original.utf8).write(to: url)
        let loaded = try ItemStore(fileURL: url).load()
        #expect(loaded[0].placement.offsetY == -30)
    }

    @Test func unsupportedVersionThrows() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{\"version\":4,\"items\":[]}".utf8).write(to: url)
        #expect(throws: ItemStoreError.unsupportedVersion(4)) {
            try ItemStore(fileURL: url).load()
        }
    }
}
