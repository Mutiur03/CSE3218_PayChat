import SwiftUI

struct NewChatView: View {
    let me: AppUser
    let onOpen: (Chat) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var found: [AppUser] = []
    @State private var info: String?
    @State private var searching = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Text("Search by name or the email they signed up with.")
                    .foregroundStyle(Theme.inkSoft)

                TextField("Name or email", text: $email)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .underlined()
                    .task(id: email) { await search() }

                if searching { ProgressView() }

                if let info {
                    Text(info).foregroundStyle(Theme.inkSoft)
                }

                ScrollView {
                    VStack(spacing: 16) {
                        ForEach(found) { user in
                            HStack(spacing: 14) {
                                AvatarView(name: user.name, photo: user.photo)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(user.name).font(.headline)
                                    Text(user.email).font(.caption).foregroundStyle(Theme.inkSoft)
                                }
                                Spacer()
                                Button("Start chat") { Task { await start(with: user) } }
                                    .buttonStyle(PrimaryButton(compact: true))
                                    .frame(width: 110)
                            }
                        }
                    }
                    .padding(.top, 8)
                }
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
        .presentationDetents([.medium, .large])
    }

    private func search() async {
        let query = email.trimmingCharacters(in: .whitespaces)
        info = nil
        guard !query.isEmpty else { found = []; searching = false; return }
        searching = true
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        do {
            let users = try await ChatService.findUsers(query).filter { $0.id != me.id }
            guard !Task.isCancelled else { return }
            found = users
            if users.isEmpty { info = "No one found with that name or email." }
        } catch {
            guard !Task.isCancelled else { return }
            found = []
            info = error.localizedDescription
        }
        searching = false
    }

    private func start(with user: AppUser) async {
        do {
            try await ChatService.openChat(me: me, other: user)
            guard let myId = me.id, let otherId = user.id else { return }
            onOpen(Chat(id: ChatService.chatId(myId, otherId), members: [myId, otherId].sorted(),
                        names: [myId: me.name, otherId: user.name]))
            dismiss()
        } catch {
            info = error.localizedDescription
        }
    }
}
