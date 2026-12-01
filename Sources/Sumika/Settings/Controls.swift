import AppKit
import SwiftUI

struct NumberField: View {
    let title: String
    @Binding var value: Double
    let unit: String

    init(_ title: String, value: Binding<Double>, unit: String) {
        self.title = title
        _value = value
        self.unit = unit
    }

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 6) {
                TextField(title, value: $value, format: .number.grouping(.never))
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                Text(unit)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 20, alignment: .leading)
            }
        }
    }
}

struct FontButton: View {
    @Binding var font: FontSetting

    var body: some View {
        Button {
            FontPanelController.shared.show(font.nsFont) { selected in
                font = FontSetting(selected)
            }
        } label: {
            Text("\(font.nsFont.displayName ?? font.nsFont.fontName) \(font.size.formatted(.number.grouping(.never)))")
                .lineLimit(1)
        }
        .onDisappear {
            FontPanelController.shared.detach()
        }
    }
}

@MainActor
final class FontPanelController: NSObject, NSFontChanging {
    static let shared = FontPanelController()

    private var current = NSFont.systemFont(ofSize: NSFont.systemFontSize)
    private var onChange: ((NSFont) -> Void)?

    func show(_ font: NSFont, onChange: @escaping (NSFont) -> Void) {
        current = font
        self.onChange = onChange
        let manager = NSFontManager.shared
        manager.target = self
        manager.setSelectedFont(font, isMultiple: false)
        manager.orderFrontFontPanel(self)
    }

    func detach() {
        onChange = nil
    }

    func changeFont(_ sender: NSFontManager?) {
        guard let sender, let onChange else { return }
        current = sender.convert(current)
        onChange(current)
    }

    func validModesForFontPanel(_ fontPanel: NSFontPanel) -> NSFontPanel.ModeMask {
        [.collection, .face, .size]
    }
}

extension HexColor {
    var swiftUIColor: Color {
        get { Color(nsColor: nsColor) }
        set { self = HexColor(NSColor(newValue)) }
    }
}
