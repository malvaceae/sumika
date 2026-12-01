import SwiftUI

struct SettingsSidebar: View {
    @Bindable var model: AppModel

    var body: some View {
        List(selection: $model.selectedItemID) {
            ForEach(model.items) { item in
                ItemRow(item: item, displayLabel: model.displayLabel(for: item.placement))
                    .tag(item.id)
            }
        }
        .listStyle(.sidebar)
        .safeAreaPadding(.top, 8)
    }
}

struct SettingsDetail: View {
    @Bindable var model: AppModel

    var body: some View {
        Group {
            if let id = model.selectedItemID, let item = model.item(id: id) {
                ItemDetailView(model: model, snapshot: item)
                    .id(id)
            } else {
                ContentUnavailableView(
                    "項目がありません",
                    systemImage: "square.dashed",
                    description: Text("追加ボタンから、デスクトップに置く項目を追加します。")
                )
            }
        }
        .confirmationDialog(
            deletionTitle,
            isPresented: Binding(
                get: { model.pendingDeletion != nil },
                set: { if !$0 { model.pendingDeletion = nil } }
            ),
            presenting: model.pendingDeletion
        ) { item in
            Button("削除", role: .destructive) {
                model.delete(id: item.id)
            }
        } message: { _ in
            Text("デスクトップ上の表示も消えます。")
        }
    }

    private var deletionTitle: String {
        let name = model.pendingDeletion?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "この項目を削除しますか？" : "「\(name)」を削除しますか？"
    }
}

private struct ItemRow: View {
    let item: DesktopItem
    let displayLabel: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name.isEmpty ? item.kind.title : item.name)
                    .lineLimit(1)
                Text(displayLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } icon: {
            Image(systemName: item.kind.symbolName)
                .foregroundStyle(item.isVisible ? .secondary : .tertiary)
        }
        .padding(.vertical, 2)
    }
}
