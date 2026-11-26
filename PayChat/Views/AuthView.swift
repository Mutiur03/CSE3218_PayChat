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
    @State private var showReset = false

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
                        Button("Forgot password?") { showReset = true }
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
        .sheet(isPresented: $showReset) { ForgotPasswordView(email: email) }
    }

    private func submit() async {
        loading = true
        error = nil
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

struct ForgotPasswordView: View {
    @EnvironmentObject var auth: AuthService
    @Environment(\.dismiss) private var dismiss
    @State var email: String
    @State private var sending = false
    @State private var sent = false
    @State private var error: String?

    private var address: String { email.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Text("Reset your password")
                    .font(Font.display(32))
                Text("Enter your account email and we'll send you a link to set a new password.")
                    .foregroundStyle(Theme.inkSoft)

                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .underlined()

                if sent {
                    Text("Reset link sent to \(address). Check your inbox and spam.")
                        .font(.footnote)
                        .foregroundStyle(Theme.incoming)
                } else if let error {
                    Text(error).font(.footnote).foregroundStyle(Theme.danger)
                }

                Button {
                    Task { await send() }
                } label: {
                    if sending { ProgressView().tint(Theme.paper) } else { Text(sent ? "Send again" : "Send reset link") }
                }
                .buttonStyle(PrimaryButton())
                .disabled(!address.contains("@") || sending)

                Spacer()
            }
            .padding(28)
            .background(Theme.paper)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(sent ? "Done" : "Cancel") { dismiss() }
                }
            }
        }
    }

    private func send() async {
        sending = true
        error = nil
        do {
            try await auth.sendPasswordReset(email: address)
            sent = true
        } catch {
            sent = false
            self.error = error.localizedDescription
        }
        sending = false
    }
}
