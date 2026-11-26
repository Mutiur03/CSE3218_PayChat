import Foundation
import FirebaseFirestore

enum ChatService {
    static var db: Firestore { Firestore.firestore() }

    static func chatId(_ a: String, _ b: String) -> String {
        [a, b].sorted().joined(separator: "_")
    }

    static func findUser(email: String) async throws -> AppUser? {
        let snap = try await db.collection("users")
            .whereField("email", isEqualTo: email.lowercased())
            .limit(to: 1)
            .getDocuments()
        return try snap.documents.first?.data(as: AppUser.self)
    }

    static func findUsers(_ query: String) async throws -> [AppUser] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        if q.contains("@") { return try await findUser(email: q).map { [$0] } ?? [] }
        // ponytail: client-side filter over the first 500 users, add a lowercase name field + prefix query if the user base grows
        let snap = try await db.collection("users").limit(to: 500).getDocuments()
        return snap.documents
            .compactMap { try? $0.data(as: AppUser.self) }
            .filter { $0.name.lowercased().contains(q) }
    }

    static func openChat(me: AppUser, other: AppUser) async throws {
        guard let myId = me.id, let otherId = other.id else { return }
        try await db.collection("chats").document(chatId(myId, otherId)).setData([
            "members": [myId, otherId].sorted(),
            "names": [myId: me.name, otherId: other.name],
            "updatedAt": Date()
        ], merge: true)
    }

    static func unreadBump(for uid: String) -> [AnyHashable: Any] {
        ["unread.\(uid)": FieldValue.increment(Int64(1))]
    }

    static func lastMessageFields(id: String, sender: String, to otherId: String) -> [AnyHashable: Any] {
        unreadBump(for: otherId).merging([
            "lastMessageId": id,
            "lastSenderId": sender,
            "lastDelivered.\(sender)": id,
            "lastRead.\(sender)": id
        ]) { $1 }
    }

    static func markRead(chatId: String, uid: String, lastMessageId: String?) async {
        guard !chatId.isEmpty, !uid.isEmpty else { return }
        var fields: [AnyHashable: Any] = ["unread.\(uid)": 0]
        if let lastMessageId {
            fields["lastRead.\(uid)"] = lastMessageId
            fields["lastDelivered.\(uid)"] = lastMessageId
        }
        try? await db.collection("chats").document(chatId).updateData(fields)
    }

    static func markDelivered(chatId: String, uid: String, messageId: String) async {
        try? await db.collection("chats").document(chatId)
            .updateData(["lastDelivered.\(uid)": messageId])
    }

    static func sendText(_ text: String, chatId: String, from uid: String, to otherId: String) async throws {
        let chatRef = db.collection("chats").document(chatId)
        let batch = db.batch()
        let msgRef = chatRef.collection("messages").document()
        batch.setData([
            "senderId": uid,
            "type": "text",
            "text": text,
            "createdAt": Date()
        ], forDocument: msgRef)
        batch.updateData(["lastMessage": text, "updatedAt": Date()]
            .merging(lastMessageFields(id: msgRef.documentID, sender: uid, to: otherId)) { $1 },
            forDocument: chatRef)
        try await batch.commit()
    }

    static func edit(_ message: Message, to text: String, chat: Chat?, chatId: String) async throws {
        guard let id = message.id else { return }
        let chatRef = db.collection("chats").document(chatId)
        let batch = db.batch()
        batch.updateData(["text": text, "edited": true], forDocument: chatRef.collection("messages").document(id))
        if chat?.lastMessageId == id { batch.updateData(["lastMessage": text], forDocument: chatRef) }
        try await batch.commit()
    }

    static func unsend(_ message: Message, chat: Chat?, chatId: String) async throws {
        guard let id = message.id else { return }
        let chatRef = db.collection("chats").document(chatId)
        let batch = db.batch()
        batch.updateData(["text": "", "unsent": true], forDocument: chatRef.collection("messages").document(id))
        if chat?.lastMessageId == id { batch.updateData(["lastMessage": "Message unsent"], forDocument: chatRef) }
        try await batch.commit()
    }

    static func requestMoney(_ amount: Int, note: String, chatId: String, from uid: String, to otherId: String) async throws {
        let chatRef = db.collection("chats").document(chatId)
        let batch = db.batch()
        let msgRef = chatRef.collection("messages").document()
        batch.setData([
            "senderId": uid,
            "type": "request",
            "text": note,
            "amount": amount,
            "status": "pending",
            "createdAt": Date()
        ], forDocument: msgRef)
        batch.updateData(["lastMessage": "Requested \(amount.taka)", "updatedAt": Date()]
            .merging(lastMessageFields(id: msgRef.documentID, sender: uid, to: otherId)) { $1 },
            forDocument: chatRef)
        try await batch.commit()
    }

    static func decline(messageId: String, chatId: String) async throws {
        try await db.collection("chats").document(chatId)
            .collection("messages").document(messageId)
            .updateData(["status": "declined"])
    }
}
