import SwiftUI
import PhotosUI

struct ProfileView: View {
    let me: AppUser
    @EnvironmentObject var auth: AuthService
    @State private var name = ""
    @State private var pickedItem: PhotosPickerItem?
    @State private var current = ""
    @State private var newPassword = ""
    @State private var busy = false
    @State private var message: String?
    @State private var failed = false

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var nameChanged: Bool { !trimmedName.isEmpty && trimmedName != me.name }
    private var canChangePassword: Bool { !current.isEmpty && newPassword.count >= 6 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    Text("Profile").font(Font.display(34))

                    HStack(spacing: 18) {
                        AvatarView(name: me.name, photo: me.photo, size: 84)
                        VStack(alignment: .leading, spacing: 10) {
                            PhotosPicker(selection: $pickedItem, matching: .images) {
                                Text(me.photo == nil ? "Add photo" : "Change photo")
                                    .font(.subheadline.weight(.semibold))
                            }
                            if me.photo != nil {
                                Button("Remove photo", role: .destructive) { run { try await auth.updatePhoto(nil) } }
                                    .font(.subheadline)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Name").font(.subheadline).foregroundStyle(Theme.inkSoft)
                        TextField("Your name", text: $name)
                            .textContentType(.name)
                            .underlined()
                        Text(me.email).font(.footnote).foregroundStyle(Theme.inkSoft)
                        Button("Save name") { run { try await auth.updateName(trimmedName) } }
                            .buttonStyle(PrimaryButton(compact: true))
                            .disabled(!nameChanged || busy)
                            .padding(.top, 4)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Password").font(.headline)
                        SecureField("Current password", text: $current)
                            .textContentType(.password)
                            .underlined()
                        SecureField("New password (6+ characters)", text: $newPassword)
                            .textContentType(.newPassword)
                            .underlined()
                        Button("Change password") {
                            run {
                                try await auth.changePassword(current: current, new: newPassword)
                                current = ""
                                newPassword = ""
                            }
                        }
                        .buttonStyle(PrimaryButton(compact: true))
                        .disabled(!canChangePassword || busy)
                        .padding(.top, 4)
                    }

                    if let message {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(failed ? Theme.danger : Theme.incoming)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.paper)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { name = me.name }
            .onChange(of: pickedItem) { _, item in
                guard let item else { return }
                run {
                    defer { pickedItem = nil }
                    guard let data = try await item.loadTransferable(type: Data.self),
                          let photo = Self.encode(data) else { throw ProfileError.badImage }
                    try await auth.updatePhoto(photo)
                }
            }
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        busy = true
        message = nil
        Task {
            do {
                try await work()
                failed = false
                message = "Saved"
            } catch {
                failed = true
                message = error.localizedDescription
            }
            busy = false
        }
    }

    private static func encode(_ data: Data) -> String? {
        guard let image = UIImage(data: data) else { return nil }
        let side: CGFloat = 256
        let scale = max(side / image.size.width, side / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let square = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2,
                                  width: size.width, height: size.height))
        }
        return square.jpegData(compressionQuality: 0.7)?.base64EncodedString()
    }

    private enum ProfileError: LocalizedError {
        case badImage
        var errorDescription: String? { "Couldn't read that image. Pick another photo." }
    }
}
