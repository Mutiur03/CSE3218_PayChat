import SwiftUI

struct ChatListView: View {
    let me: AppUser
    @ObservedObject var store: ChatListStore
    @State private var showNewChat = false
    @State private var opened: Chat?
    @State private var pending: Chat?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Text("Chats").font(Font.display(34))
                    Spacer()
                    AccountMenu(me: me)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 12)

                if store.chats.isEmpty { empty } else { list }
            }
            .background(Theme.paper)
            .overlay(alignment: .bottomTrailing) {
                Button { showNewChat = true } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Theme.onGold)
                        .frame(width: 58, height: 58)
                        .background(Theme.gold, in: Circle())
                        .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
                }
                .padding(.trailing, 24)
                .padding(.bottom, 20)
                .accessibilityLabel("New chat")
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showNewChat, onDismiss: { opened = pending; pending = nil }) {
                NewChatView(me: me) { pending = $0 }
            }
            .navigationDestination(isPresented: Binding(
                get: { opened != nil },
                set: { if !$0 { opened = nil } }
            )) {
                if let opened { ChatView(chat: opened, me: me) }
            }
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(store.chats) { chat in
                    NavigationLink {
                        ChatView(chat: chat, me: me)
                    } label: {
                        ChatRow(chat: chat, myId: me.id ?? "",
                                photo: chat.otherId(me: me.id ?? "").flatMap { store.photos[$0] })
                    }
                    .buttonStyle(.plain)
                    Hairline().padding(.leading, 84)
                }
            }
            .padding(.bottom, 90)
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("No chats yet")
                .font(Font.display(24))
            Text("Find a friend by name or email to start your first chat.")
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
    var photo: String? = nil

    private var unread: Int { chat.unreadCount(me: myId) }

    var body: some View {
        HStack(spacing: 14) {
            AvatarView(name: chat.otherName(me: myId), photo: photo)
            VStack(alignment: .leading, spacing: 3) {
                Text(chat.otherName(me: myId))
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                Text(chat.lastMessage ?? "No messages yet")
                    .font(unread > 0 ? .subheadline.weight(.semibold) : .subheadline)
                    .foregroundStyle(unread > 0 ? Theme.ink : Theme.inkSoft)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                if let date = chat.updatedAt {
                    Text(date.formatted(date: .omitted, time: .shortened))
                        .font(.caption.weight(unread > 0 ? .semibold : .regular))
                        .foregroundStyle(unread > 0 ? Theme.incoming : Theme.inkSoft)
                }
                if unread > 0 {
                    Text(unread > 99 ? "99+" : "\(unread)")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(Theme.incoming, in: Capsule())
                        .accessibilityLabel("\(unread) unread")
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}
