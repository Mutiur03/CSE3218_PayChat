import Foundation
import FirebaseFirestore

// users/{uid}
struct AppUser: Codable, Identifiable {
    @DocumentID var id: String?
    var name: String
    var email: String
    var balance: Int
}

// chats/{uidA_uidB}
struct Chat: Codable, Identifiable {
    @DocumentID var id: String?
    var members: [String]
    var names: [String: String]
    var lastMessage: String?
    var updatedAt: Date?
    var unread: [String: Int]?   // uid -> messages that user hasn't seen
    var lastMessageId: String?
    var lastSenderId: String?
    var lastDelivered: [String: String]?  // uid -> newest message id their app received
    var lastRead: [String: String]?       // uid -> newest message id they've seen

    func unreadCount(me: String) -> Int { max(unread?[me] ?? 0, 0) }

    func otherName(me: String) -> String {
        names.first { $0.key != me }?.value ?? "Unknown"
    }
}

enum MessageType: String, Codable {
    case text, payment, request
}

enum RequestStatus: String, Codable {
    case pending, paid, declined
}

// Delivery state of a message I sent.
enum DeliveryStatus {
    case sending, sent, delivered, seen
}

// chats/{chatId}/messages/{id}
struct Message: Codable, Identifiable {
    @DocumentID var id: String?
    var senderId: String
    var type: MessageType
    var text: String
    var amount: Int?
    var status: RequestStatus?
    var txId: String?
    var createdAt: Date
}

// txns/{id}
struct Txn: Codable, Identifiable {
    @DocumentID var id: String?
    var from: String
    var to: String
    var fromName: String
    var toName: String
    var amount: Int
    var createdAt: Date
    var type: String?          // "recharge" for top-ups, nil for transfers

    var isRecharge: Bool { type == "recharge" }
}
