import Foundation
import FirebaseFirestore

enum PayError: LocalizedError {
    case insufficientBalance
    var errorDescription: String? { "Not enough balance." }
}

enum PaymentService {
    static let maxRecharge = 5000

    // Demo top-up: credit my balance and save a "recharge" txn in one batch.
    // Firestore rules only allow this if both writes match.
    static func recharge(amount: Int, me: AppUser) async throws {
        guard let myId = me.id, amount > 0, amount <= maxRecharge else { return }
        let db = Firestore.firestore()
        let txRef = db.collection("txns").document()
        let batch = db.batch()
        batch.setData([
            "type": "recharge",
            "from": myId,
            "to": myId,
            "fromName": me.name,
            "toName": me.name,
            "amount": amount,
            "participants": [myId],
            "createdAt": Date()
        ], forDocument: txRef)
        batch.updateData([
            "balance": FieldValue.increment(Int64(amount)),
            "lastTxId": txRef.documentID
        ], forDocument: db.collection("users").document(myId))
        try await batch.commit()
    }

    // One atomic Firestore transaction:
    // debit sender, credit receiver, save txn record, post payment message,
    // update chat preview, and (if paying a request) mark it paid.
    // Either everything is written or nothing is.
    static func send(
        amount: Int,
        note: String,
        from me: AppUser,
        toId: String,
        toName: String,
        chatId: String,
        payingRequestId: String? = nil
    ) async throws {
        guard let myId = me.id else { return }
        let db = Firestore.firestore()
        let senderRef = db.collection("users").document(myId)
        let receiverRef = db.collection("users").document(toId)
        let txRef = db.collection("txns").document()
        let chatRef = db.collection("chats").document(chatId)
        let msgRef = chatRef.collection("messages").document()
        let txId = txRef.documentID
        let now = Date()

        _ = try await db.runTransaction { (transaction, errorPointer) -> Any? in
            do {
                let sender = try transaction.getDocument(senderRef)
                let balance = sender.data()?["balance"] as? Int ?? 0
                guard balance >= amount else {
                    errorPointer?.pointee = PayError.insufficientBalance as NSError
                    return nil
                }

                transaction.updateData([
                    "balance": FieldValue.increment(Int64(-amount)),
                    "lastTxId": txId
                ], forDocument: senderRef)

                transaction.updateData([
                    "balance": FieldValue.increment(Int64(amount)),
                    "lastTxId": txId
                ], forDocument: receiverRef)

                transaction.setData([
                    "from": myId,
                    "to": toId,
                    "fromName": me.name,
                    "toName": toName,
                    "amount": amount,
                    "participants": [myId, toId],
                    "createdAt": now
                ], forDocument: txRef)

                transaction.setData([
                    "senderId": myId,
                    "type": "payment",
                    "text": note,
                    "amount": amount,
                    "txId": txId,
                    "createdAt": now
                ], forDocument: msgRef)

                transaction.updateData(
                    (["lastMessage": "Sent \(amount.taka)", "updatedAt": now] as [AnyHashable: Any])
                        .merging(ChatService.lastMessageFields(
                            id: msgRef.documentID, sender: myId, to: toId)) { $1 },
                    forDocument: chatRef)

                if let requestId = payingRequestId {
                    transaction.updateData(
                        ["status": "paid", "txId": txId],
                        forDocument: chatRef.collection("messages").document(requestId)
                    )
                }
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }
}
