import AppKit

enum DisplayCatalog {
    @MainActor
    static func current() -> [DisplaySnapshot] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return nil
            }
            let displayID = number.uint32Value
            let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)
                .flatMap { CFUUIDCreateString(nil, $0.takeRetainedValue()) as String? }
                ?? "display-\(displayID)"
            return DisplaySnapshot(uuid: uuid, name: screen.localizedName, frame: DisplayRect(screen.frame))
        }
    }
}

extension DisplayRect {
    init(_ rect: NSRect) {
        self.init(x: rect.origin.x, y: rect.origin.y, width: rect.width, height: rect.height)
    }

    var nsRect: NSRect {
        NSRect(x: x, y: y, width: width, height: height)
    }
}
