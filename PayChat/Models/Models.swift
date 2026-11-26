import Foundation
import FirebaseFirestore

struct AppUser: Codable, Identifiable {
    @DocumentID var id: String?
    var name: String
    var email: String
    var balance: Int
    var photo: String?
}

struct Chat: Codable, Identifiable {
    @DocumentID var id: String?
    var members: [String]
    var names: [String: String]
    var lastMessage: String?
    var updatedAt: Date?
    var unread: [String: Int]?
    var lastMessageId: String?
    var lastSenderId: String?
    var lastDelivered: [String: String]?
    var lastRead: [String: String]?

    func unreadCount(me: String) -> Int { max(unread?[me] ?? 0, 0) }

    func otherId(me: String) -> String? { members.first { $0 != me } }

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

enum DeliveryStatus {
    case sending, sent, delivered, seen
}

struct Message: Codable, Identifiable {
    @DocumentID var id: String?
    var senderId: String
    var type: MessageType
    var text: String
    var amount: Int?
    var status: RequestStatus?
    var txId: String?
    var edited: Bool?
    var unsent: Bool?
    var createdAt: Date
}

struct Txn: Codable, Identifiable {
    @DocumentID var id: String?
    var from: String
    var to: String
    var fromName: String
    var toName: String
    var amount: Int
    var createdAt: Date
    var type: String?

    var isRecharge: Bool { type == "recharge" }
}
