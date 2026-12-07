import SwiftUI

@main
struct AntigravityRemoteApp: App {
    @StateObject private var connection = ConnectionManager()
    @StateObject private var scanner = BonjourScanner()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(connection)
                .environmentObject(scanner)
        }
    }
}
