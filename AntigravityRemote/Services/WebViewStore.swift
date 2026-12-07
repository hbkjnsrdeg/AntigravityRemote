import Foundation
import UIKit
import WebKit

final class WebViewStore: NSObject, ObservableObject {

    @Published private(set) var canGoBack: Bool = false
    @Published private(set) var canGoForward: Bool = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var isLoading: Bool = false
    @Published private(set) var pageTitle: String = "AntigravityRemote"
    @Published private(set) var currentURLString: String = ""
    @Published private(set) var loadErrorMessage: String?

    let webView: WKWebView

    var onNetworkFailure: (() -> Void)?
    var trustSelfSigned: Bool = true
    var desktopUA: Bool = false {
        didSet { applyUserAgent() }
    }

    private var observations: [NSKeyValueObservation] = []
    private var lastRequestedURLString: String = ""

    private static let desktopUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore.default()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = true

        registerObservers()
    }

    private func registerObservers() {
        observations.append(webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
            let value = view.estimatedProgress
            DispatchQueue.main.async { self?.progress = value }
        })
        observations.append(webView.observe(\.canGoBack, options: [.new]) { [weak self] view, _ in
            let value = view.canGoBack
            DispatchQueue.main.async { self?.canGoBack = value }
        })
        observations.append(webView.observe(\.canGoForward, options: [.new]) { [weak self] view, _ in
            let value = view.canGoForward
            DispatchQueue.main.async { self?.canGoForward = value }
        })
        observations.append(webView.observe(\.isLoading, options: [.new]) { [weak self] view, _ in
            let value = view.isLoading
            DispatchQueue.main.async { self?.isLoading = value }
        })
        observations.append(webView.observe(\.title, options: [.new]) { [weak self] view, _ in
            let value = view.title ?? "AntigravityRemote"
            DispatchQueue.main.async { self?.pageTitle = value }
        })
        observations.append(webView.observe(\.url, options: [.new]) { [weak self] view, _ in
            let value = view.url?.absoluteString ?? ""
            DispatchQueue.main.async { self?.currentURLString = value }
        })
    }

    // MARK: - 导航

    func load(urlString: String, force: Bool = false) {
        guard !urlString.isEmpty, let url = URL(string: urlString) else { return }
        if !force && lastRequestedURLString == urlString && webView.url != nil {
            return
        }
        lastRequestedURLString = urlString
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.cachePolicy = .useProtocolCachePolicy
        webView.load(request)
    }

    func openHome(urlString: String) {
        lastRequestedURLString = ""
        load(urlString: urlString, force: true)
    }

    func reload() {
        loadErrorMessage = nil
        if webView.url == nil, let target = URL(string: lastRequestedURLString) {
            webView.load(URLRequest(url: target))
            return
        }
        webView.reload()
    }

    func stopLoading() {
        webView.stopLoading()
    }

    func goBack() {
        if webView.canGoBack { webView.goBack() }
    }

    func goForward() {
        if webView.canGoForward { webView.goForward() }
    }

    func applyUserAgent() {
        if desktopUA {
            webView.customUserAgent = WebViewStore.desktopUserAgent
        } else {
            webView.customUserAgent = nil
        }
    }

    static func clearAllWebsiteData(completion: (() -> Void)? = nil) {
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        store.removeData(ofTypes: types, modifiedSince: Date(timeIntervalSince1970: 0)) {
            DispatchQueue.main.async {
                completion?()
            }
        }
    }

    static func clearCacheOnly(completion: (() -> Void)? = nil) {
        let store = WKWebsiteDataStore.default()
        let types: Set<String> = [
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeDiskCache,
            WKWebsiteDataTypeOfflineWebApplicationCache
        ]
        store.removeData(ofTypes: types, modifiedSince: Date(timeIntervalSince1970: 0)) {
            DispatchQueue.main.async {
                completion?()
            }
        }
    }

    func clearWebsiteData(completion: (() -> Void)? = nil) {
        WebViewStore.clearAllWebsiteData(completion: completion)
    }

    func clearCacheOnly(completion: (() -> Void)? = nil) {
        WebViewStore.clearCacheOnly(completion: completion)
    }

    // MARK: - 弹窗

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        guard var top = windows.first(where: { $0.isKeyWindow })?.rootViewController ?? windows.first?.rootViewController else {
            return nil
        }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }

    private var isPresentingAlert = false

    private func presentAlert(title: String,
                              message: String,
                              textFieldDefault: String?,
                              showCancel: Bool,
                              completion: @escaping (String?) -> Void) {
        let present = { [weak self] in
            guard let self = self else { return }
            guard let host = self.topViewController() else {
                completion(nil)
                return
            }
            if self.isPresentingAlert {
                completion(nil)
                return
            }
            self.isPresentingAlert = true

            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            if textFieldDefault != nil {
                alert.addTextField { field in
                    field.text = textFieldDefault
                    field.autocapitalizationType = .none
                    field.autocorrectionType = .no
                }
            }
            alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
                self.isPresentingAlert = false
                let text = alert.textFields?.first?.text
                completion(textFieldDefault == nil ? "" : text)
            })
            if showCancel {
                alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in
                    self.isPresentingAlert = false
                    completion(nil)
                })
            }
            host.present(alert, animated: true, completion: nil)
        }

        if Thread.isMainThread {
            present()
        } else {
            DispatchQueue.main.async { present() }
        }
    }
}

extension WebViewStore: WKNavigationDelegate {

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loadErrorMessage = nil
        isLoading = true
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        isLoading = true
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        loadErrorMessage = nil
        progress = 1.0
        currentURLString = webView.url?.absoluteString ?? currentURLString
        pageTitle = webView.title ?? pageTitle
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        loadErrorMessage = "渲染进程被系统回收，正在重载"
        webView.reload()
    }

    private func handleNavigationError(_ error: Error) {
        let nsError = error as NSError

        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        if nsError.domain == "WebKitErrorDomain" && (nsError.code == 102 || nsError.code == 101) {
            return
        }

        isLoading = false
        progress = 0
        loadErrorMessage = nsError.localizedDescription
        onNetworkFailure?()
    }

    func webView(_ webView: WKWebView,
                 didReceive challenge: URLAuthenticationChallenge,
                 completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           trustSelfSigned,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        completionHandler(.performDefaultHandling, nil)
    }
}

extension WebViewStore: WKUIDelegate {

    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        presentAlert(title: webView.url?.host ?? "提示",
                     message: message,
                     textFieldDefault: nil,
                     showCancel: false) { _ in
            completionHandler()
        }
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        presentAlert(title: webView.url?.host ?? "确认",
                     message: message,
                     textFieldDefault: nil,
                     showCancel: true) { text in
            completionHandler(text != nil)
        }
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        presentAlert(title: webView.url?.host ?? "输入",
                     message: prompt,
                     textFieldDefault: defaultText ?? "",
                     showCancel: true) { text in
            completionHandler(text)
        }
    }
}
