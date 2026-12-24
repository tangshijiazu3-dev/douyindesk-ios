import SwiftUI
import WebKit

/// 把 BrowserModel 里的 WKWebView 放进 SwiftUI 界面。
struct WebViewContainer: UIViewRepresentable {
    @ObservedObject var model: BrowserModel

    func makeUIView(context: Context) -> WKWebView {
        model.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        // 不需要更新
    }
}