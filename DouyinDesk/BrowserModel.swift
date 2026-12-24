import UIKit
import WebKit
import Combine

/// 负责 WKWebView 的创建、伪装成 Mac 桌面浏览器、以及给界面提供操作接口。
final class BrowserModel: NSObject, ObservableObject {

    static let homeURL = URL(string: "https://www.douyin.com/")!

    /// Mac 版 Safari 的 UA，让抖音返回电脑版页面。
    static let desktopUA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15"

    let webView: WKWebView

    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var zoom: CGFloat = 0.78
    @Published var hint: String? = nil

    private var hintWork: DispatchWorkItem?
    private var didApplyAutoZoom = false
    private var userTouchedZoom = false

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        // 允许网页自动播放带声音的视频（刷抖音的关键）
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.javaScriptCanOpenWindowsAutomatically = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let controller = WKUserContentController()
        let spoof = """
        (function () {
          try {
            Object.defineProperty(navigator, 'platform', { get: function () { return 'MacIntel'; } });
            Object.defineProperty(navigator, 'vendor', { get: function () { return 'Apple Computer, Inc.'; } });
            Object.defineProperty(navigator, 'maxTouchPoints', { get: function () { return 0; } });
          } catch (e) {}
        })();
        """
        controller.addUserScript(WKUserScript(source: spoof,
                                              injectionTime: .atDocumentStart,
                                              forMainFrameOnly: false))
        configuration.userContentController = controller

        self.webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        webView.customUserAgent = Self.desktopUA
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.pageZoom = zoom

        loadHome()
    }

    // MARK: - 操作

    func loadHome() {
        webView.load(URLRequest(url: Self.homeURL))
    }

    func goBack() {
        if webView.canGoBack { webView.goBack() }
    }

    func goForward() {
        if webView.canGoForward { webView.goForward() }
    }

    func reload() {
        webView.reload()
    }

    func zoomIn() { setZoom(zoom + 0.06) }

    func zoomOut() { setZoom(zoom - 0.06) }

    func setZoom(_ value: CGFloat) {
        userTouchedZoom = true
        let clamped = min(max(value, 0.45), 1.30)
        zoom = clamped
        webView.pageZoom = clamped
        flashHint("缩放 \(Int((clamped * 100).rounded()))%")
    }

    /// 模拟鼠标滚轮向上下滚动，用来“刷”下一条 / 上一条视频。
    /// - Parameter direction: 1 表示下一条，-1 表示上一条
    func feed(direction: Int) {
        let js = """
        (function () {
          var x = window.innerWidth / 2;
          var y = window.innerHeight / 2;
          var target = document.elementFromPoint(x, y) || document.body;
          var ev = new WheelEvent('wheel', {
            deltaY: \(direction) * 900,
            bubbles: true,
            cancelable: true,
            view: window
          });
          target.dispatchEvent(ev);
          var node = target;
          while (node && node !== document.body) {
            if (node.scrollHeight > node.clientHeight + 10) {
              node.scrollBy({ top: \(direction) * node.clientHeight * 0.9, behavior: 'smooth' });
              break;
            }
            node = node.parentElement;
          }
          window.scrollBy({ top: \(direction) * window.innerHeight * 0.9, behavior: 'smooth' });
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
        flashHint(direction > 0 ? "下一条" : "上一条")
    }

    private func flashHint(_ text: String) {
        hintWork?.cancel()
        hint = text
        let work = DispatchWorkItem { [weak self] in
            self?.hint = nil
        }
        hintWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
    }

    private func sync() {
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }
}

// MARK: - WKNavigationDelegate

extension BrowserModel: WKNavigationDelegate {

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        sync()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        sync()

        // 第一次加载完成后，按屏幕宽度自动选一个合适的缩放比例：
        // 电脑版抖音大约需要 1080pt 宽的视口，手机横屏约 850pt，所以默认缩到 ~0.8。
        if !didApplyAutoZoom {
            didApplyAutoZoom = true
            let width = webView.bounds.width
            if width > 0 && !userTouchedZoom {
                let auto = min(max(width / 1080.0, 0.60), 1.0)
                zoom = auto
                webView.pageZoom = auto
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        sync()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        sync()
        // 忽略 douyin:// 之类的唤起 App 链接跳转失败，以及被新页面打断的加载
        let ns = error as NSError
        if ns.code == NSURLErrorUnsupportedURL || ns.code == 102 || ns.code == NSURLErrorCancelled {
            return
        }
    }
}

// MARK: - WKUIDelegate

extension BrowserModel: WKUIDelegate {

    /// 网页里 target=_blank 的链接 / window.open，直接在当前 WebView 中打开。
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }

    /// 网页弹窗（比如“打开抖音 App”）直接关掉，不打断浏览。
    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}