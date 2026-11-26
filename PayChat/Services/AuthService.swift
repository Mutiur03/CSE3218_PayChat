import Foundation
import FirebaseAuth
import FirebaseFirestore
import CryptoKit

@MainActor
final class AuthService: ObservableObject {
    @Published var uid: String?
    @Published var user: AppUser?
    @Published var profileError: String?
    @Published var profileMissing = false

    private var authHandle: AuthStateDidChangeListenerHandle?
    private var userListener: ListenerRegistration?

    init() {
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, firebaseUser in
            Task { @MainActor in self?.attach(uid: firebaseUser?.uid) }
        }
    }

    private func attach(uid: String?) {
        userListener?.remove()
        user = nil
        self.uid = uid
        guard let uid else { return }
        profileMissing = false
        userListener = Firestore.firestore().collection("users").document(uid)
            .addSnapshotListener(includeMetadataChanges: true) { [weak self] snap, error in
                let user = try? snap?.data(as: AppUser.self)
                let missing = snap != nil && snap?.exists == false && snap?.metadata.isFromCache == false
                Task { @MainActor in
                    guard let self else { return }
                    if let error {
                        print("PayChat profile listener error:", error)
                        self.profileError = "Couldn't load profile: \(error.localizedDescription)"
                    }
                    if user != nil { self.profileError = nil }
                    self.profileMissing = missing
                    if missing {
                        self.profileError = "This account's profile was never saved (sign-up didn't finish)."
                    }
                    self.user = user
                }
            }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard let self, self.uid == uid, self.user == nil, self.profileError == nil else { return }
            self.profileError = "Can't reach Firestore. Check your internet connection."
        }
    }

    func signIn(email: String, password: String) async throws {
        _ = try await Auth.auth().signIn(withEmail: email, password: password)
    }

    func sendPasswordReset(email: String) async throws {
        try await Auth.auth().sendPasswordReset(withEmail: email)
    }

    func signUp(name: String, email: String, password: String, pin: String) async throws {
        let result = try await Auth.auth().createUser(withEmail: email, password: password)
        let uid = result.user.uid
        let ref = Firestore.firestore().collection("users").document(uid)
        do {
            try await ref.setData([
                "name": name,
                "email": email.lowercased(),
                "balance": 1000
            ])
            try await ref.collection("private").document("security")
                .setData(["pinHash": Self.hash(pin, uid: uid)])
        } catch {
            print("PayChat signUp Firestore error:", error)
            try? await ref.delete()
            try? await result.user.delete()
            try? Auth.auth().signOut()
            profileError = "Account setup failed: \(error.localizedDescription)"
            throw error
        }
    }

    func updateName(_ name: String) async throws {
        guard let uid else { return }
        let db = Firestore.firestore()
        try await db.collection("users").document(uid).updateData(["name": name])
        let chats = try await db.collection("chats").whereField("members", arrayContains: uid).getDocuments()
        let batch = db.batch()
        for doc in chats.documents { batch.updateData(["names.\(uid)": name], forDocument: doc.reference) }
        try await batch.commit()
    }

    func updatePhoto(_ base64: String?) async throws {
        guard let uid else { return }
        try await Firestore.firestore().collection("users").document(uid)
            .updateData(["photo": base64 ?? FieldValue.delete()])
    }

    func changePassword(current: String, new: String) async throws {
        guard let user = Auth.auth().currentUser, let email = user.email else { return }
        try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: current))
        try await user.updatePassword(to: new)
    }

    func deleteIncompleteAccount() async {
        do {
            try await Auth.auth().currentUser?.delete()
        } catch {
            print("PayChat delete account error:", error)
            profileError = "Couldn't delete account: \(error.localizedDescription). Sign in again, then retry."
            return
        }
        signOut()
    }

    func signOut() {
        profileMissing = false
        profileError = nil
        try? Auth.auth().signOut()
    }

    static func verifyPin(_ pin: String) async -> Bool {
        guard let uid = Auth.auth().currentUser?.uid else { return false }
        let snap = try? await Firestore.firestore()
            .collection("users").document(uid)
            .collection("private").document("security")
            .getDocument()
        return snap?.data()?["pinHash"] as? String == hash(pin, uid: uid)
    }

    static func hash(_ pin: String, uid: String) -> String {
        SHA256.hash(data: Data((uid + pin).utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }
}
