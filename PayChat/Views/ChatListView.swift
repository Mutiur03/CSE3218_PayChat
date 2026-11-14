import SwiftUI

struct ChatListView: View {
    let me: AppUser
    @StateObject private var store = ChatListStore()
    @State private var showNewChat = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Text("Chats").font(Font.display(34))
                    Spacer()
                    Button { showNewChat = true } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 40, height: 40)
                            .background(Theme.surface, in: Circle())
                            .overlay(Circle().stroke(Theme.rule, lineWidth: 1))
                    }
                    .accessibilityLabel("New chat")
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 12)

                if store.chats.isEmpty { empty } else { list }
            }
            .background(Theme.paper)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showNewChat) { NewChatView(me: me) }
            .onAppear { if let id = me.id { store.start(uid: id) } }
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(store.chats) { chat in
                    NavigationLink {
                        ChatView(chat: chat, me: me)
                    } label: {
                        ChatRow(chat: chat, myId: me.id ?? "")
                    }
                    .buttonStyle(.plain)
                    Hairline().padding(.leading, 84)
                }
            }
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("No chats yet")
                .font(Font.display(24))
            Text("Find a friend by email to start your first chat.")
                .foregroundStyle(Theme.inkSoft)
            Button("Start a chat") { showNewChat = true }
                .buttonStyle(PrimaryButton())
                .padding(.top, 8)
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 32)
    }
}

struct ChatRow: View {
    let chat: Chat
    let myId: String

    var body: some View {
        HStack(spacing: 14) {
            AvatarView(name: chat.otherName(me: myId))
            VStack(alignment: .leading, spacing: 3) {
                Text(chat.otherName(me: myId))
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                Text(chat.lastMessage ?? "No messages yet")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
            }
            Spacer()
            if let date = chat.updatedAt {
                Text(date.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(Theme.inkSoft)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}
