import SwiftUI
import FirebaseCore

@main
struct PayChatApp: App {
    @StateObject private var auth: AuthService

    init() {
        FirebaseApp.configure()
        _auth = StateObject(wrappedValue: AuthService())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(auth)
                .tint(Theme.ink)
        }
    }
}
