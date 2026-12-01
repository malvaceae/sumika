import Foundation
import Testing
@testable import Sumika

struct DesktopItemTests {
    @Test func refreshIntervalHasAFloor() {
        var item = DesktopItem.new(kind: .command, placement: .sample())
        item.refreshInterval = 0.2
        #expect(item.effectiveRefreshInterval == 1)
        item.refreshInterval = 10
        #expect(item.effectiveRefreshInterval == 10)
        item.refreshInterval = 0
        #expect(item.effectiveRefreshInterval == nil)
        item.refreshInterval = nil
        #expect(item.effectiveRefreshInterval == nil)
    }

    @Test func styleChangesKeepTheRefreshSource() {
        let item = DesktopItem.new(kind: .command, placement: .sample())
        var styled = item
        guard case .command(var content) = styled.content else {
            Issue.record("コマンドの項目ではありません")
            return
        }
        content.font.size = 40
        styled.content = .command(content)
        styled.name = "別の名前"
        #expect(styled.refreshSource == item.refreshSource)
        content.command = "uptime"
        styled.content = .command(content)
        #expect(styled.refreshSource != item.refreshSource)
    }

    @Test(arguments: ["https://example.com/a.svg", "http://example.com", " https://example.com/b.svg "])
    func webURLAcceptsHTTP(text: String) throws {
        #expect(try SVGURLContent(url: text, zoom: 1).webURL().host() == "example.com")
    }

    @Test(arguments: ["file:///tmp/a.svg", "https://", "", "example.com"])
    func webURLRejectsOtherInput(text: String) {
        #expect(throws: ItemContentError.invalidURL) {
            try SVGURLContent(url: text, zoom: 1).webURL()
        }
    }

    @Test func localHTMLNeedsAnExistingFile() throws {
        #expect(throws: ItemContentError.missingFile) {
            try LocalHTMLContent(path: " ", zoom: 1).fileURL()
        }
        #expect(throws: ItemContentError.fileNotFound) {
            try LocalHTMLContent(path: "/nonexistent/\(UUID().uuidString).html", zoom: 1).fileURL()
        }
        #expect(throws: ItemContentError.fileNotFound) {
            try LocalHTMLContent(path: NSTemporaryDirectory(), zoom: 1).fileURL()
        }
    }

    @Test func hexColorParsesAndFormats() {
        #expect(HexColor(hex: "#12abff") == HexColor(red: 0x12, green: 0xAB, blue: 0xFF))
        #expect(HexColor(hex: "12ABFF")?.hex == "#12ABFF")
        #expect(HexColor(hex: "#12AB") == nil)
        #expect(HexColor(hex: "#GGGGGG") == nil)
    }
}
