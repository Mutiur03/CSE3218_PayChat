import Foundation
import FirebaseFirestore

enum ChatService {
    static var db: Firestore { Firestore.firestore() }

    // Same id for both people, so one pair = one chat.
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

    static func openChat(me: AppUser, other: AppUser) async throws {
        guard let myId = me.id, let otherId = other.id else { return }
        try await db.collection("chats").document(chatId(myId, otherId)).setData([
            "members": [myId, otherId].sorted(),
            "names": [myId: me.name, otherId: other.name],
            "updatedAt": Date()
        ], merge: true)
    }

    // Field path for "one more unread message for this user".
    static func unreadBump(for uid: String) -> [AnyHashable: Any] {
        ["unread.\(uid)": FieldValue.increment(Int64(1))]
    }

    static func markRead(chatId: String, uid: String) async {
        guard !chatId.isEmpty, !uid.isEmpty else { return }
        try? await db.collection("chats").document(chatId)
            .updateData(["unread.\(uid)": 0])
    }

    static func sendText(_ text: String, chatId: String, from uid: String, to otherId: String) async throws {
        let chatRef = db.collection("chats").document(chatId)
        let batch = db.batch()
        batch.setData([
            "senderId": uid,
            "type": "text",
            "text": text,
            "createdAt": Date()
        ], forDocument: chatRef.collection("messages").document())
        batch.updateData(["lastMessage": text, "updatedAt": Date()]
            .merging(unreadBump(for: otherId)) { $1 }, forDocument: chatRef)
        try await batch.commit()
    }

    static func requestMoney(_ amount: Int, note: String, chatId: String, from uid: String, to otherId: String) async throws {
        let chatRef = db.collection("chats").document(chatId)
        let batch = db.batch()
        batch.setData([
            "senderId": uid,
            "type": "request",
            "text": note,
            "amount": amount,
            "status": "pending",
            "createdAt": Date()
        ], forDocument: chatRef.collection("messages").document())
        batch.updateData(["lastMessage": "Requested \(amount.taka)", "updatedAt": Date()]
            .merging(unreadBump(for: otherId)) { $1 }, forDocument: chatRef)
        try await batch.commit()
    }

    static func decline(messageId: String, chatId: String) async throws {
        try await db.collection("chats").document(chatId)
            .collection("messages").document(messageId)
            .updateData(["status": "declined"])
    }
}
