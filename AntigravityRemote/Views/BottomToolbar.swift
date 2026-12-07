import SwiftUI
import UIKit

struct BottomToolbar: View {
    @ObservedObject var store: WebViewStore
    @EnvironmentObject private var connection: ConnectionManager
    @Binding var isImmersive: Bool

    var body: some View {
        HStack(spacing: 0) {
            ToolButton(systemName: "chevron.left", enabled: store.canGoBack) {
                store.goBack()
            }
            ToolButton(systemName: "chevron.right", enabled: store.canGoForward) {
                store.goForward()
            }
            ToolButton(systemName: "house") {
                store.openHome(urlString: connection.activeURLString)
            }
            ToolButton(systemName: store.isLoading ? "xmark" : "arrow.clockwise") {
                if store.isLoading {
                    store.stopLoading()
                } else {
                    store.reload()
                }
            }
            ToolButton(systemName: "arrow.down.right.and.arrow.up.left") {
                isImmersive = true
            }
        }
        .padding(.horizontal, 6)
        .background(Color(UIColor.secondarySystemBackground))
    }
}
