import AppKit

final class TextContentView: NSView {
    private let label = NSTextField(wrappingLabelWithString: "")

    var text: String {
        get { label.stringValue }
        set { label.stringValue = newValue }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        label.isSelectable = false
        label.drawsBackground = false
        label.translatesAutoresizingMaskIntoConstraints = false
        label.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor),
            label.leadingAnchor.constraint(equalTo: leadingAnchor),
            label.trailingAnchor.constraint(equalTo: trailingAnchor),
            label.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { nil }

    override var isOpaque: Bool { false }

    override func layout() {
        super.layout()
        if label.preferredMaxLayoutWidth != bounds.width {
            label.preferredMaxLayoutWidth = bounds.width
        }
    }

    func apply(_ content: CommandContent) {
        label.font = content.font.nsFont
        label.textColor = content.color.nsColor
        label.alignment = content.alignment.nsTextAlignment
    }
}

extension FontSetting {
    var nsFont: NSFont {
        let size = CGFloat(size)
        if let name, let font = NSFont(name: name, size: size) {
            return font
        }
        return .systemFont(ofSize: size)
    }

    init(_ font: NSFont) {
        let isSystem = font.familyName == NSFont.systemFont(ofSize: font.pointSize).familyName
        self.init(name: isSystem ? nil : font.fontName, size: Double(font.pointSize))
    }
}

extension HexColor {
    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
    }

    init(_ color: NSColor) {
        let converted = color.usingColorSpace(.sRGB) ?? .white
        func component(_ value: CGFloat) -> UInt8 {
            UInt8((min(max(value, 0), 1) * 255).rounded())
        }
        self.init(
            red: component(converted.redComponent),
            green: component(converted.greenComponent),
            blue: component(converted.blueComponent)
        )
    }
}

extension TextAlignmentSetting {
    var nsTextAlignment: NSTextAlignment {
        switch self {
        case .left: .left
        case .center: .center
        case .right: .right
        }
    }
}
