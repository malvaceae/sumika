import SwiftUI

struct ItemDetailView: View {
    let model: AppModel
    let snapshot: DesktopItem

    private var id: UUID { snapshot.id }

    var body: some View {
        let item = itemBinding
        Form {
            Section {
                Toggle("表示する", isOn: item.isVisible)
                TextField("名前", text: item.name)
                LabeledContent("種類", value: item.wrappedValue.kind.title)
                RefreshIntervalRows(interval: item.refreshInterval)
            } header: {
                Text("項目")
            } footer: {
                if item.wrappedValue.refreshInterval == nil {
                    Text("定期的に更新しない項目は、表示したときと「今すぐ更新」で読み込みます。")
                }
            }
            ContentSection(content: item.content)
            PlacementSection(model: model, placement: item.placement)
            StatusSection(status: model.status(id: id))
        }
        .formStyle(.grouped)
    }

    private var itemBinding: Binding<DesktopItem> {
        Binding(
            get: { model.item(id: id) ?? snapshot },
            set: { model.update($0) }
        )
    }
}

private struct RefreshIntervalRows: View {
    @Binding var interval: TimeInterval?

    var body: some View {
        Toggle("定期的に更新する", isOn: Binding(
            get: { interval != nil },
            set: { interval = $0 ? 60 : nil }
        ))
        if let current = interval {
            NumberField("更新間隔", value: Binding(
                get: { current },
                set: { interval = max($0, DesktopItem.minimumRefreshInterval) }
            ), unit: "秒")
        }
    }
}

private struct StatusSection: View {
    let status: ItemStatus

    var body: some View {
        Section("状態") {
            LabeledContent("最終更新") {
                HStack(spacing: 6) {
                    if status.isRunning {
                        ProgressView()
                            .controlSize(.small)
                    }
                    if let date = status.lastSuccess {
                        Text(date, format: .dateTime.year().month().day().hour().minute().second())
                    } else {
                        Text("まだ更新していません")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if let error = status.lastError {
                Text(error)
                    .foregroundStyle(.red)
                    .font(.callout)
                    .textSelection(.enabled)
            }
        }
    }
}
