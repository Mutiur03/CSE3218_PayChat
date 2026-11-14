import SwiftUI

// Step 1: amount on a number pad. Step 2 (send only): PIN or Face ID.
struct MoneySheet: View {
    let mode: MoneyMode
    let me: AppUser
    let otherName: String
    let onConfirm: @MainActor (Int, String) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @FocusState private var noteFocused: Bool
    @State private var amountText = ""
    @State private var note = ""
    @State private var askPin = false
    @State private var busy = false
    @State private var error: String?

    private var amount: Int { Int(amountText) ?? 0 }
    private var overBalance: Bool { mode == .send && amount > me.balance }
    private var canSubmit: Bool { amount > 0 && !overBalance && !busy }

    var body: some View {
        NavigationStack {
            Group {
                if askPin {
                    PinPadView(title: "Send \(amount.taka) to \(otherName)") {
                        try await onConfirm(amount, note)
                        dismiss()
                    }
                } else {
                    form
                }
            }
            .background(Theme.paper)
            .navigationTitle(mode == .send ? "Send money" : "Request money")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var form: some View {
        VStack(spacing: 0) {
            Text(mode == .send ? "To \(otherName)" : "From \(otherName)")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSoft)
                .padding(.top, 24)

            Text(amount == 0 ? "৳0" : amount.taka)
                .font(Font.display(64).monospacedDigit())
                .foregroundStyle(amount == 0 ? Theme.inkSoft : Theme.ink)
                .padding(.top, 8)

            Text(mode == .send ? "Balance \(me.balance.taka)" : " ")
                .font(.footnote)
                .foregroundStyle(overBalance ? Theme.danger : Theme.inkSoft)
                .padding(.top, 4)

            TextField("Add a note", text: $note)
                .focused($noteFocused)
                .submitLabel(.done)
                .onSubmit { noteFocused = false }
                .underlined()
                .padding(.horizontal, 32)
                .padding(.top, 20)

            if let error {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(Theme.danger)
                    .padding(.top, 8)
            }

            Spacer()

            if !noteFocused {
                KeypadView(
                    onDigit: addDigit,
                    onDelete: { if !amountText.isEmpty { amountText.removeLast() } }
                )
                .padding(.horizontal, 16)
            }

            Button(mode == .send ? "Continue" : "Request \(amount == 0 ? "" : amount.taka)") {
                if mode == .send {
                    askPin = true
                } else {
                    Task { await sendRequest() }
                }
            }
            .buttonStyle(PrimaryButton(money: true))
            .disabled(!canSubmit)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
    }

    private func addDigit(_ d: String) {
        guard amountText.count < 6 else { return }
        if amountText.isEmpty && d == "0" { return }
        amountText.append(d)
    }

    private func sendRequest() async {
        busy = true
        do {
            try await onConfirm(amount, note)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
        busy = false
    }
}

// Used when paying a request from the chat.
struct PinSheet: View {
    let title: String
    let action: @MainActor () async throws -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PinPadView(title: title) {
                try await action()
                dismiss()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
