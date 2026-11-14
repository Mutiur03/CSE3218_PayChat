import SwiftUI

// Picks the screen based on login state.
struct RootView: View {
    @EnvironmentObject var auth: AuthService

    var body: some View {
        if auth.uid == nil {
            AuthView()
        } else if let me = auth.user {
            MainTabView(me: me)
        } else {
            VStack(spacing: 16) {
                if let err = auth.profileError {
                    Text(err)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                } else {
                    ProgressView("Loading your account…")
                }
                if auth.profileMissing {
                    Button("Delete account & sign up again") {
                        Task { await auth.deleteIncompleteAccount() }
                    }
                    .font(.footnote.weight(.semibold))
                }
                // Only offer sign out when loading has actually failed.
                if auth.profileError != nil {
                    Button("Sign out") { auth.signOut() }
                        .font(.footnote)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.paper)
        }
    }
}

struct MainTabView: View {
    let me: AppUser

    var body: some View {
        TabView {
            ChatListView(me: me)
                .tabItem { Label("Chats", systemImage: "bubble.left.and.bubble.right") }
            WalletView(me: me)
                .tabItem { Label("Wallet", systemImage: "creditcard") }
        }
    }
}
