import SwiftUI

enum MoneyMode: String, Identifiable {
    case send, request
    var id: String { rawValue }
}

struct ChatView: View {
    let chat: Chat
    let me: AppUser
    @StateObject private var store: MessageStore
    @State private var text = ""
    @State private var moneyMode: MoneyMode?
    @State private var payingRequest: Message?
    @State private var error: String?

    init(chat: Chat, me: AppUser) {
        self.chat = chat
        self.me = me
        _store = StateObject(wrappedValue: MessageStore(chatId: chat.id ?? ""))
    }

    private var myId: String { me.id ?? "" }
    private var otherId: String { chat.members.first { $0 != myId } ?? "" }
    private var otherName: String { chat.otherName(me: myId) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(store.messages) { message in
                        MessageBubble(
                            message: message,
                            isMine: message.senderId == myId,
                            otherName: otherName,
                            status: message.senderId == myId
                                ? store.status(of: message, otherId: otherId) : nil,
                            onPay: { payingRequest = message },
                            onDecline: { decline(message) }
                        )
                        .id(message.id)
                    }
                }
                .padding()
            }
            .background(Theme.paper)
            .defaultScrollAnchor(.bottom)
            .onChange(of: store.messages.count) {
                withAnimation { proxy.scrollTo(store.messages.last?.id, anchor: .bottom) }
                // New message arrived while I'm looking at the chat: it's read.
                if store.messages.last?.senderId != myId { markRead() }
            }
            .onChange(of: store.messages.last?.id) {
                if store.messages.last?.senderId != myId { markRead() }
            }
        }
        .safeAreaInset(edge: .bottom) { inputBar }
        .navigationTitle(otherName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { store.start(); markRead() }
        .onDisappear { store.stop(); markRead() }
        .sheet(item: $moneyMode) { mode in
            MoneySheet(mode: mode, me: me, otherName: otherName) { amount, note in
                try await handleMoney(mode, amount: amount, note: note)
            }
        }
        .sheet(item: $payingRequest) { request in
            PinSheet(title: "Pay \((request.amount ?? 0).taka) to \(otherName)") {
                try await pay(request)
            }
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { error != nil },
            set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(error ?? "")
        }
    }

    private var inputBar: some View {
        HStack(spacing: 10) {
            // The one gold control in the chat: money lives behind it.
            Menu {
                Button { moneyMode = .send } label: {
                    Label("Send money", systemImage: "arrow.up.right")
                }
                Button { moneyMode = .request } label: {
                    Label("Request money", systemImage: "arrow.down.left")
                }
            } label: {
                Text("৳")
                    .font(Font.display(22))
                    .foregroundStyle(Theme.onGold)
                    .frame(width: 38, height: 38)
                    .background(Theme.gold, in: Circle())
            }
            .accessibilityLabel("Send or request money")

            TextField("Message", text: $text, axis: .vertical)
                .lineLimit(1...4)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.rule, lineWidth: 1))

            Button(action: sendText) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.paper)
                    .frame(width: 38, height: 38)
                    .background(Theme.ink, in: Circle())
            }
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.3 : 1)
            .accessibilityLabel("Send message")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Theme.paper)
        .overlay(alignment: .top) { Hairline() }
    }

    private func sendText() {
        let message = text.trimmingCharacters(in: .whitespacesAndNewlines)
        text = ""
        Task {
            do { try await ChatService.sendText(message, chatId: store.chatId, from: myId, to: otherId) }
            catch { self.error = error.localizedDescription }
        }
    }

    private func handleMoney(_ mode: MoneyMode, amount: Int, note: String) async throws {
        switch mode {
        case .send:
            try await PaymentService.send(amount: amount, note: note, from: me,
                                          toId: otherId, toName: otherName, chatId: store.chatId)
        case .request:
            try await ChatService.requestMoney(amount, note: note, chatId: store.chatId, from: myId, to: otherId)
        }
    }

    private func pay(_ request: Message) async throws {
        try await PaymentService.send(amount: request.amount ?? 0, note: request.text, from: me,
                                      toId: request.senderId, toName: otherName,
                                      chatId: store.chatId, payingRequestId: request.id)
    }

    private func markRead() {
        let chatId = store.chatId, uid = myId
        // Only the newest message the server has confirmed.
        let lastId = store.messages.last { !store.pendingIds.contains($0.id ?? "") }?.id
        if lastId != nil, store.chat?.lastRead?[uid] == lastId,
           store.chat?.unreadCount(me: uid) == 0 { return }
        Task { await ChatService.markRead(chatId: chatId, uid: uid, lastMessageId: lastId) }
    }

    private func decline(_ request: Message) {
        guard let id = request.id else { return }
        Task {
            do { try await ChatService.decline(messageId: id, chatId: store.chatId) }
            catch { self.error = error.localizedDescription }
        }
    }
}
