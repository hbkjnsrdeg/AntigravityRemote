import SwiftUI
import UIKit

struct RootView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @EnvironmentObject private var scanner: BonjourScanner
    @StateObject private var store = WebViewStore()

    @State private var isImmersive: Bool = false
    @State private var showSettings: Bool = false
    @State private var showErrorAlert: Bool = false
    @State private var errorMessage: String = ""

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if !isImmersive {
                    StatusBarView(isImmersive: $isImmersive, showSettings: $showSettings)
                    ThinProgressBar(progress: store.progress)
                        .opacity(store.isLoading ? 1.0 : 0.0)
                        .animation(.easeOut(duration: 0.15))
                }

                ZStack(alignment: .top) {
                    WebPanelView(store: store)
                        .background(Color(UIColor.systemBackground))

                    if isImmersive {
                        immersiveExitOverlay
                    }
                }

                if let message = store.loadErrorMessage, !isImmersive {
                    errorBanner(message: message)
                }

                if !isImmersive {
                    BottomToolbar(store: store, isImmersive: $isImmersive)
                }
            }
            .navigationBarTitle("", displayMode: .inline)
            .navigationBarHidden(true)
            .statusBar(hidden: isImmersive)
            .edgesIgnoringSafeArea(isImmersive ? .all : [])
        }
        .navigationViewStyle(.stack)
        .onAppear(perform: bootstrap)
        .onChange(of: connection.activeURLString) { newValue in
            guard !newValue.isEmpty else { return }
            store.load(urlString: newValue)
        }
        .onChange(of: connection.activeProfile?.id) { _ in
            applyProfileSettings()
        }
        .onChange(of: connection.channel) { _ in
            applyProfileSettings()
        }
        .onChange(of: connection.lastErrorMessage) { newValue in
            guard let message = newValue, !message.isEmpty else { return }
            errorMessage = message
            showErrorAlert = true
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(connection)
                .environmentObject(scanner)
        }
        .alert(isPresented: $showErrorAlert) {
            Alert(title: Text("网络提示"),
                  message: Text(errorMessage),
                  primaryButton: .default(Text("重新探测")) { connection.probeNow() },
                  secondaryButton: .cancel(Text("好")))
        }
    }

    private var immersiveExitOverlay: some View {
        HStack {
            Spacer()
            Button(action: {
                isImmersive = false
            }) {
                Image(systemName: "arrow.down.right.and.arrow.up.left")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .padding(9)
                    .background(Color.black.opacity(0.38))
                    .clipShape(Circle())
            }
            .padding(.top, 12)
            .padding(.trailing, 12)
        }
    }

    private func errorBanner(message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.orange)
            Text(message)
                .font(.system(size: 11))
                .foregroundColor(Color(UIColor.secondaryLabel))
                .lineLimit(1)
            Spacer(minLength: 6)
            Button(action: {
                store.reload()
            }) {
                Text("重试")
                    .font(.system(size: 11, weight: .semibold))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(Color.orange.opacity(0.12))
    }

    private func bootstrap() {
        applyProfileSettings()
        if store.currentURLString.isEmpty {
            store.load(urlString: connection.activeURLString, force: true)
        }
    }

    private func applyProfileSettings() {
        guard let profile = connection.activeProfile else { return }
        store.trustSelfSigned = profile.trustSelfSigned
        store.desktopUA = profile.desktopUA
        store.onNetworkFailure = { [weak connection] in
            connection?.handleWebLoadFailure()
        }
    }
}
