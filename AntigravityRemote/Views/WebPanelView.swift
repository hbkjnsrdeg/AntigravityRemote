import SwiftUI
import UIKit
import WebKit

struct WebPanelView: UIViewRepresentable {
    @ObservedObject var store: WebViewStore

    func makeUIView(context: Context) -> WKWebView {
        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = UIColor.systemGray
        refreshControl.addTarget(context.coordinator,
                                 action: #selector(Coordinator.handleRefresh(_:)),
                                 for: .valueChanged)
        store.webView.scrollView.refreshControl = refreshControl
        context.coordinator.refreshControl = refreshControl
        return store.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store)
    }

    final class Coordinator: NSObject {
        private let store: WebViewStore
        weak var refreshControl: UIRefreshControl?

        init(store: WebViewStore) {
            self.store = store
            super.init()
        }

        @objc func handleRefresh(_ sender: UIRefreshControl) {
            store.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.refreshControl?.endRefreshing()
            }
        }
    }
}
