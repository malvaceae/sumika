import SwiftUI
import UniformTypeIdentifiers

struct ContentSection: View {
    @Binding var content: ItemContent

    var body: some View {
        switch content {
        case .command(let value):
            CommandSection(content: Binding(get: { value }, set: { content = .command($0) }))
        case .localHTML(let value):
            LocalHTMLSection(content: Binding(get: { value }, set: { content = .localHTML($0) }))
        case .htmlCommand(let value):
            HTMLCommandSection(content: Binding(get: { value }, set: { content = .htmlCommand($0) }))
        case .svgURL(let value):
            SVGURLSection(content: Binding(get: { value }, set: { content = .svgURL($0) }))
        }
    }
}

private struct CommandSection: View {
    @Binding var content: CommandContent

    var body: some View {
        Section {
            CommandField(command: $content.command)
            LabeledContent("フォント") {
                FontButton(font: $content.font)
            }
            ColorPicker("文字色", selection: $content.color.swiftUIColor, supportsOpacity: false)
            LabeledContent("揃え") {
                Picker("揃え", selection: $content.alignment) {
                    ForEach(TextAlignmentSetting.allCases) { alignment in
                        Image(systemName: alignment.symbolName)
                            .accessibilityLabel(alignment.title)
                            .help(alignment.title)
                            .tag(alignment)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }
        } header: {
            Text("内容")
        } footer: {
            Text("シェルで実行し、標準出力を表示します。表示は\(String(OutputLimit.characters))文字までで、失敗した理由は「状態」に出ます。")
        }
    }
}

private struct HTMLCommandSection: View {
    @Binding var content: HTMLCommandContent

    var body: some View {
        Section {
            CommandField(command: $content.command)
            ZoomField(zoom: $content.zoom)
        } header: {
            Text("内容")
        } footer: {
            Text("シェルで実行し、標準出力をHTMLとして表示します。表示は\(String(OutputLimit.characters))文字までで、失敗した理由は「状態」に出ます。")
        }
    }
}

private struct LocalHTMLSection: View {
    @Binding var content: LocalHTMLContent
    @State private var isChoosingFile = false

    var body: some View {
        Section {
            LabeledContent("ファイル") {
                HStack {
                    TextField("ファイル", text: $content.path, prompt: Text("HTMLファイルのパス"))
                        .labelsHidden()
                    Button("選択…") {
                        isChoosingFile = true
                    }
                }
            }
            ZoomField(zoom: $content.zoom)
        } header: {
            Text("内容")
        } footer: {
            Text("同じフォルダにあるCSSやJavaScriptも読み込みます。")
        }
        .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.html]) { result in
            if case .success(let url) = result {
                content.path = url.path(percentEncoded: false)
            }
        }
    }
}

private struct SVGURLSection: View {
    @Binding var content: SVGURLContent

    var body: some View {
        Section {
            TextField("URL", text: $content.url, prompt: Text("https://"))
            ZoomField(zoom: $content.zoom)
        } header: {
            Text("内容")
        } footer: {
            Text("httpまたはhttpsのURLを指定します。")
        }
    }
}

private struct CommandField: View {
    @Binding var command: String

    var body: some View {
        TextField("コマンド", text: $command, axis: .vertical)
            .font(.body.monospaced())
            .lineLimit(1...6)
            .autocorrectionDisabled()
    }
}

private struct ZoomField: View {
    @Binding var zoom: Double

    var body: some View {
        NumberField("倍率", value: Binding(
            get: { (zoom * 100).rounded() },
            set: { zoom = max($0, 1) / 100 }
        ), unit: "%")
    }
}
