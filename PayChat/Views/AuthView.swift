import SwiftUI

struct AuthView: View {
    @EnvironmentObject var auth: AuthService
    @State private var isSignUp = false
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var pin = ""
    @State private var error: String?
    @State private var loading = false
    @State private var notice: String?

    private var isValid: Bool {
        let base = email.contains("@") && password.count >= 6
        return isSignUp ? base && !name.isEmpty && pin.count == 4 : base
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("PayChat")
                    .font(Font.display(20))
                    .padding(.top, 24)

                Text(isSignUp ? "Open your wallet" : "Welcome back")
                    .font(Font.display(44))
                    .padding(.top, 72)

                Text(isSignUp
                     ? "Chat with friends and settle up in the same thread."
                     : "Pick up your chats and your balance.")
                    .foregroundStyle(Theme.inkSoft)
                    .padding(.top, 10)

                VStack(spacing: 4) {
                    if isSignUp {
                        TextField("Full name", text: $name)
                            .textContentType(.name)
                            .underlined()
                    }
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .underlined()
                    SecureField("Password (6+ characters)", text: $password)
                        .underlined()
                    if !isSignUp {
                        Button("Forgot password?") { Task { await resetPassword() } }
                            .font(.footnote.weight(.medium))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.top, 8)
                    }
                    if isSignUp {
                        SecureField("4-digit payment PIN", text: $pin)
                            .keyboardType(.numberPad)
                            .underlined()
                            .onChange(of: pin) { pin = String(pin.filter(\.isNumber).prefix(4)) }
                    }
                }
                .padding(.top, 32)

                if let notice {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(Theme.incoming)
                        .padding(.top, 12)
                }

                if let error = error ?? auth.profileError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(Theme.danger)
                        .padding(.top, 12)
                }

                Button {
                    Task { await submit() }
                } label: {
                    if loading {
                        ProgressView().tint(Theme.paper)
                    } else {
                        Text(isSignUp ? "Create account" : "Log in")
                    }
                }
                .buttonStyle(PrimaryButton())
                .disabled(!isValid || loading)
                .padding(.top, 28)

                Button(isSignUp ? "I already have an account" : "Create an account") {
                    error = nil
                    withAnimation { isSignUp.toggle() }
                }
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.top, 20)

                if isSignUp {
                    Text("You start with \(1000.taka) of demo money.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSoft)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }
            }
            .padding(.horizontal, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.paper)
    }

    private func resetPassword() async {
        error = nil
        notice = nil
        let address = email.trimmingCharacters(in: .whitespaces)
        guard address.contains("@") else {
            error = "Enter your email above, then tap Forgot password."
            return
        }
        do {
            try await auth.sendPasswordReset(email: address)
            notice = "Reset link sent to \(address). Check your inbox and spam."
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func submit() async {
        loading = true
        error = nil
        notice = nil
        auth.profileError = nil
        do {
            if isSignUp {
                try await auth.signUp(name: name.trimmingCharacters(in: .whitespaces),
                                      email: email, password: password, pin: pin)
            } else {
                try await auth.signIn(email: email, password: password)
            }
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }
}
