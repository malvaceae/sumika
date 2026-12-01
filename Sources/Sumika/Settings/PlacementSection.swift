import SwiftUI

struct PlacementSection: View {
    let model: AppModel
    @Binding var placement: Placement

    var body: some View {
        Section("配置") {
            Picker("ディスプレイ", selection: displaySelection) {
                ForEach(model.displays) { display in
                    Text(display.name).tag(display.uuid)
                }
                if !model.isConnected(placement) {
                    Text(model.displayLabel(for: placement)).tag(placement.displayUUID)
                }
            }
            LabeledContent("基準") {
                AnchorPicker(anchor: $placement.anchor)
            }
            NumberField(placement.anchor.horizontalOffsetTitle, value: $placement.offsetX, unit: "pt")
            NumberField(placement.anchor.verticalOffsetTitle, value: $placement.offsetY, unit: "pt")
            NumberField("幅", value: positive($placement.width), unit: "pt")
            NumberField("高さ", value: positive($placement.height), unit: "pt")
        }
    }

    private var displaySelection: Binding<String> {
        Binding(
            get: { DisplayLayout.display(for: placement, in: model.displays)?.uuid ?? placement.displayUUID },
            set: { uuid in
                guard let display = model.displays.first(where: { $0.matches(uuid) }) else { return }
                placement.displayUUID = display.uuid
                placement.displayName = display.name
            }
        )
    }

    private func positive(_ value: Binding<Double>) -> Binding<Double> {
        Binding(
            get: { value.wrappedValue },
            set: { value.wrappedValue = max($0, Double(DesktopFrameView.minimumSize)) }
        )
    }
}

private struct AnchorPicker: View {
    @Binding var anchor: ScreenAnchor

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(ScreenAnchor.grid, id: \.self) { row in
                GridRow {
                    ForEach(row) { value in
                        Button {
                            anchor = value
                        } label: {
                            Image(systemName: value == anchor ? "circle.fill" : "circle")
                                .foregroundStyle(value == anchor ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                                .frame(width: 18, height: 18)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(value.title)
                        .accessibilityLabel(value.title)
                        .accessibilityAddTraits(value == anchor ? .isSelected : [])
                    }
                }
            }
        }
    }
}
