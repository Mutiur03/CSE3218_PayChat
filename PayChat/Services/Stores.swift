import Foundation
import FirebaseFirestore

// Small live lists backed by Firestore snapshot listeners.

@MainActor
final class ChatListStore: ObservableObject {
    @Published var chats: [Chat] = []
    private var listener: ListenerRegistration?
    private var uid = ""

    var totalUnread: Int { chats.reduce(0) { $0 + $1.unreadCount(me: uid) } }

    // Tell senders their newest message reached this device.
    private func ackDelivered(_ chats: [Chat], uid: String) {
        for chat in chats {
            guard let chatId = chat.id,
                  let lastId = chat.lastMessageId,
                  chat.lastSenderId != uid,
                  chat.lastDelivered?[uid] != lastId else { continue }
            Task { await ChatService.markDelivered(chatId: chatId, uid: uid, messageId: lastId) }
        }
    }

    func start(uid: String) {
        guard listener == nil else { return }
        self.uid = uid
        listener = Firestore.firestore().collection("chats")
            .whereField("members", arrayContains: uid)
            .addSnapshotListener { [weak self] snap, _ in
                let chats = (snap?.documents ?? [])
                    .compactMap { try? $0.data(as: Chat.self) }
                    .sorted { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }
                let fromServer = snap?.metadata.isFromCache == false
                Task { @MainActor in
                    self?.chats = chats
                    if fromServer { self?.ackDelivered(chats, uid: uid) }
                }
            }
    }
}

@MainActor
final class MessageStore: ObservableObject {
    @Published var messages: [Message] = []
    @Published var pendingIds: Set<String> = []   // not yet saved on the server
    @Published var chat: Chat?                    // live copy for delivered/seen markers
    let chatId: String
    private var listener: ListenerRegistration?
    private var chatListener: ListenerRegistration?

    init(chatId: String) {
        self.chatId = chatId
    }

    func start() {
        guard listener == nil else { return }
        let chatRef = Firestore.firestore().collection("chats").document(chatId)
        listener = chatRef
            .collection("messages")
            .order(by: "createdAt")
            .addSnapshotListener(includeMetadataChanges: true) { [weak self] snap, _ in
                let docs = snap?.documents ?? []
                let messages = docs.compactMap { try? $0.data(as: Message.self) }
                let pending = Set(docs.filter { $0.metadata.hasPendingWrites }.map(\.documentID))
                Task { @MainActor in
                    self?.messages = messages
                    self?.pendingIds = pending
                }
            }
        chatListener = chatRef.addSnapshotListener { [weak self] snap, _ in
            let chat = try? snap?.data(as: Chat.self)
            Task { @MainActor in self?.chat = chat }
        }
    }

    func stop() {
        listener?.remove()
        listener = nil
        chatListener?.remove()
        chatListener = nil
    }

    // Status of a message I sent, from the other person's markers.
    func status(of message: Message, otherId: String) -> DeliveryStatus {
        guard let id = message.id else { return .sending }
        if pendingIds.contains(id) { return .sending }
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return .sent }
        func reached(_ markerId: String?) -> Bool {
            guard let markerId, let i = messages.firstIndex(where: { $0.id == markerId }) else { return false }
            return i >= index
        }
        if reached(chat?.lastRead?[otherId]) { return .seen }
        if reached(chat?.lastDelivered?[otherId]) { return .delivered }
        return .sent
    }
}

@MainActor
final class TxnStore: ObservableObject {
    @Published var txns: [Txn] = []
    private var listener: ListenerRegistration?

    func start(uid: String) {
        guard listener == nil else { return }
        listener = Firestore.firestore().collection("txns")
            .whereField("participants", arrayContains: uid)
            .addSnapshotListener { [weak self] snap, _ in
                let txns = (snap?.documents ?? [])
                    .compactMap { try? $0.data(as: Txn.self) }
                    .sorted { $0.createdAt > $1.createdAt }
                Task { @MainActor in self?.txns = txns }
            }
    }
}
