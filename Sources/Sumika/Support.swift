import AppKit
import Darwin

extension Notification.Name {
    static let sumikaOpenSettings = Notification.Name("app.sumika.Sumika.openSettings")
}

/// 設定ファイルを同時に書き換えるプロセスを一つに保つ。
final class InstanceLock {
    private var handle: FileHandle?

    func acquire(at url: URL) -> Bool {
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
        } catch {
            return true
        }
        let fd = open(url.path, O_CREAT | O_RDWR, 0o644)
        if fd < 0 {
            return true
        }
        if flock(fd, LOCK_EX | LOCK_NB) != 0 {
            close(fd)
            return false
        }
        handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        return true
    }
}

enum CommandText {
    static let displayLimit = 65_536

    static func limited(_ text: String, truncated: Bool = false) -> String {
        guard truncated || text.count > displayLimit else { return text }
        let take = min(displayLimit, text.count)
        let end = text.index(text.startIndex, offsetBy: take)
        return String(text[..<end]) + "\n…（表示を切り詰めました）"
    }
}

enum RefreshInterval {
    static let minimum = 1.0

    static func normalized(_ value: Double?) -> Double? {
        guard let value, value > 0 else { return nil }
        return max(value, minimum)
    }
}

final class BoundedBytes {
    let limit: Int
    private let lock = NSLock()
    private var data = Data()
    private var truncated = false

    init(limit: Int) {
        self.limit = limit
    }

    func append(_ chunk: Data) {
        guard !chunk.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        let room = limit - data.count
        if room <= 0 {
            truncated = true
            return
        }
        if chunk.count > room {
            data.append(chunk.prefix(room))
            truncated = true
        } else {
            data.append(chunk)
        }
    }

    func snapshot() -> (data: Data, truncated: Bool) {
        lock.lock()
        defer { lock.unlock() }
        return (data, truncated)
    }
}

func webURL(from text: String?) -> URL? {
    guard let text, let url = URL(string: text) else { return nil }
    let scheme = url.scheme?.lowercased()
    guard scheme == "http" || scheme == "https", let host = url.host, !host.isEmpty else {
        return nil
    }
    return url
}

enum SupportPaths {
    static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Sumika", isDirectory: true)
    }

    static var items: URL { directory.appendingPathComponent("items.json") }
    static var status: URL { directory.appendingPathComponent("status.json") }
}

struct ItemRuntimeStatus: Codable, Equatable {
    var id: UUID
    var kind: String
    var reloadCount: Int
    var lastRefresh: Date?
    var lastError: String?
    var running: Bool
}

enum StatusFile {
    static func write(_ statuses: [ItemRuntimeStatus]) {
        do {
            try FileManager.default.createDirectory(at: SupportPaths.directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(statuses.sorted { $0.id.uuidString < $1.id.uuidString })
            try data.write(to: SupportPaths.status, options: .atomic)
        } catch {
            // 状態ファイルは確認用。失敗しても表示は続ける。
        }
    }
}

enum DisplayCatalog {
    static func current() -> [DisplaySnapshot] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return nil
            }
            let cgID = CGDirectDisplayID(number.uint32Value)
            let uuid: String
            if let unmanaged = CGDisplayCreateUUIDFromDisplayID(cgID) {
                let cfUUID = unmanaged.takeRetainedValue()
                uuid = (CFUUIDCreateString(nil, cfUUID) as String?) ?? "cgdisplay:\(cgID)"
            } else {
                uuid = "cgdisplay:\(cgID)"
            }
            return DisplaySnapshot(
                uuid: uuid,
                name: screen.localizedName,
                cgDirectDisplayID: cgID,
                frame: DisplayRect(screen.frame)
            )
        }
    }
}

extension DisplayRect {
    init(_ rect: NSRect) {
        self.init(x: Double(rect.origin.x), y: Double(rect.origin.y), width: Double(rect.width), height: Double(rect.height))
    }

    var nsRect: NSRect {
        NSRect(x: x, y: y, width: width, height: height)
    }
}

extension ScreenAnchor {
    var label: String {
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
}

func hex(from color: NSColor) -> String {
    let converted = color.usingColorSpace(.sRGB) ?? color
    let red = Int((converted.redComponent * 255).rounded())
    let green = Int((converted.greenComponent * 255).rounded())
    let blue = Int((converted.blueComponent * 255).rounded())
    return String(format: "#%02X%02X%02X", red, green, blue)
}

func color(from hex: String?) -> NSColor {
    guard var text = hex?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
        return .white
    }
    if text.hasPrefix("#") {
        text.removeFirst()
    }
    guard text.count == 6, let value = Int(text, radix: 16) else {
        return .white
    }
    return NSColor(
        srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
        green: CGFloat((value >> 8) & 0xFF) / 255,
        blue: CGFloat(value & 0xFF) / 255,
        alpha: 1
    )
}

func presentError(_ error: Error) {
    presentMessage("Sumika", error.localizedDescription)
}

func presentMessage(_ title: String, _ text: String) {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = text
    alert.runModal()
}
