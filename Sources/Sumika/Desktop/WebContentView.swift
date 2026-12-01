import AppKit
import WebKit

enum WebSource: Sendable {
    case file(URL)
    case remote(URL)
    case html(String)
}

struct WebLoadError: LocalizedError {
    var message: String
    var errorDescription: String? { message }
}

final class WebContentView: NSView, WKNavigationDelegate {
    private static let transparencyScript = """
        document.documentElement.style.background = 'transparent';
        if (document.body) {
            document.body.style.background = 'transparent';
            document.body.style.margin = '0';
            const style = document.createElement('style');
            style.textContent = '::-webkit-scrollbar { display: none; }';
            document.head.appendChild(style);
        }
        """

    private let webView: WKWebView
    private var pending: (navigation: WKNavigation, continuation: CheckedContinuation<Void, any Error>)?

    var onContentProcessTermination: (() -> Void)?

    var zoom: Double = 1 {
        didSet { webView.pageZoom = zoom }
    }

    override init(frame frameRect: NSRect) {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.addUserScript(WKUserScript(
            source: Self.transparencyScript,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))
        webView = WKWebView(frame: frameRect, configuration: configuration)
        super.init(frame: frameRect)
        webView.navigationDelegate = self
        webView.setValue(false, forKey: "drawsBackground")
        webView.underPageBackgroundColor = .clear
        webView.allowsMagnification = false
        webView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { nil }

    override var isOpaque: Bool { false }

    func load(_ source: WebSource) async throws {
        cancelLoading()
        let navigation: WKNavigation? = switch source {
        case .file(let url):
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        case .remote(let url):
            webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData))
        case .html(let html):
            webView.loadHTMLString(html, baseURL: nil)
        }
        guard let navigation else {
            throw WebLoadError(message: "読み込みを開始できませんでした")
        }
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                pending = (navigation, continuation)
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancelLoading()
            }
        }
    }

    func cancelLoading() {
        guard pending != nil else { return }
        webView.stopLoading()
        resolve(nil, with: .failure(CancellationError()))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.pageZoom = zoom
        resolve(navigation, with: .success(()))
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        fail(navigation, error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        fail(navigation, error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        resolve(nil, with: .failure(WebLoadError(message: "表示用のプロセスが終了しました")))
        onContentProcessTermination?()
    }

    private func fail(_ navigation: WKNavigation?, _ error: any Error) {
        let error = error as NSError
        if error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled {
            resolve(navigation, with: .failure(CancellationError()))
        } else {
            resolve(navigation, with: .failure(WebLoadError(message: String(error.localizedDescription.prefix(500)))))
        }
    }

    private func resolve(_ navigation: WKNavigation?, with result: Result<Void, any Error>) {
        guard let pending else { return }
        if let navigation, navigation !== pending.navigation {
            return
        }
        self.pending = nil
        pending.continuation.resume(with: result)
    }
}
