import SwiftUI

struct NewChatView: View {
    let me: AppUser
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var found: AppUser?
    @State private var info: String?
    @State private var searching = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Text("Search by the email they signed up with.")
                    .foregroundStyle(Theme.inkSoft)

                HStack(spacing: 12) {
                    TextField("Friend's email", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .underlined()
                    Button("Find") { Task { await search() } }
                        .fontWeight(.semibold)
                        .disabled(email.isEmpty || searching)
                }

                if searching { ProgressView() }

                if let info {
                    Text(info).foregroundStyle(Theme.inkSoft)
                }

                if let user = found {
                    HStack(spacing: 14) {
                        AvatarView(name: user.name)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(user.name).font(.headline)
                            Text(user.email).font(.caption).foregroundStyle(Theme.inkSoft)
                        }
                        Spacer()
                        Button("Start chat") { Task { await start(with: user) } }
                            .buttonStyle(PrimaryButton(compact: true))
                            .frame(width: 110)
                    }
                    .padding(.top, 8)
                }

                Spacer()
            }
            .padding(24)
            .background(Theme.paper)
            .navigationTitle("New chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func search() async {
        found = nil
        info = nil
        if email.lowercased() == me.email {
            info = "That's your own email."
            return
        }
        searching = true
        found = try? await ChatService.findUser(email: email)
        if found == nil { info = "No one has signed up with that email." }
        searching = false
    }

    private func start(with user: AppUser) async {
        do {
            try await ChatService.openChat(me: me, other: user)
            dismiss()
        } catch {
            info = error.localizedDescription
        }
    }
}
