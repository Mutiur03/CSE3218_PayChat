import Foundation
import FirebaseFirestore

// Small live lists backed by Firestore snapshot listeners.

@MainActor
final class ChatListStore: ObservableObject {
    @Published var chats: [Chat] = []
    private var listener: ListenerRegistration?
    private var uid = ""

    var totalUnread: Int { chats.reduce(0) { $0 + $1.unreadCount(me: uid) } }

    func start(uid: String) {
        guard listener == nil else { return }
        self.uid = uid
        listener = Firestore.firestore().collection("chats")
            .whereField("members", arrayContains: uid)
            .addSnapshotListener { [weak self] snap, _ in
                let chats = (snap?.documents ?? [])
                    .compactMap { try? $0.data(as: Chat.self) }
                    .sorted { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }
                Task { @MainActor in self?.chats = chats }
            }
    }
}

@MainActor
final class MessageStore: ObservableObject {
    @Published var messages: [Message] = []
    let chatId: String
    private var listener: ListenerRegistration?

    init(chatId: String) {
        self.chatId = chatId
    }

    func start() {
        guard listener == nil else { return }
        listener = Firestore.firestore()
            .collection("chats").document(chatId)
            .collection("messages")
            .order(by: "createdAt")
            .addSnapshotListener { [weak self] snap, _ in
                let messages = (snap?.documents ?? []).compactMap { try? $0.data(as: Message.self) }
                Task { @MainActor in self?.messages = messages }
            }
    }

    func stop() {
        listener?.remove()
        listener = nil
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
