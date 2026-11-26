import Foundation
import FirebaseFirestore

@MainActor
final class ChatListStore: ObservableObject {
    @Published var chats: [Chat] = []
    private var listener: ListenerRegistration?
    @Published var photos: [String: String] = [:]
    private var photoListeners: [String: ListenerRegistration] = [:]
    private var uid = ""

    private func watchPhotos(_ chats: [Chat], uid: String) {
        for id in chats.compactMap({ $0.otherId(me: uid) }) where photoListeners[id] == nil {
            photoListeners[id] = Firestore.firestore().collection("users").document(id)
                .addSnapshotListener { [weak self] snap, _ in
                    let photo = snap?.data()?["photo"] as? String
                    Task { @MainActor in self?.photos[id] = photo }
                }
        }
    }

    var totalUnread: Int { chats.reduce(0) { $0 + $1.unreadCount(me: uid) } }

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
                    self?.watchPhotos(chats, uid: uid)
                    if fromServer { self?.ackDelivered(chats, uid: uid) }
                }
            }
    }
}

@MainActor
final class MessageStore: ObservableObject {
    @Published var messages: [Message] = []
    @Published var pendingIds: Set<String> = []
    @Published var chat: Chat?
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
