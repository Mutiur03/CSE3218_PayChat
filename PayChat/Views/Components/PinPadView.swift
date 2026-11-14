import SwiftUI
import UIKit
import LocalAuthentication

// Calls onVerified only after the PIN or Face ID passes.
struct PinPadView: View {
    let title: String
    let onVerified: @MainActor () async throws -> Void

    @State private var pin = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        VStack(spacing: 28) {
            Text(title)
                .font(.display(24))
                .multilineTextAlignment(.center)
                .padding(.top, 28)

            HStack(spacing: 20) {
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .fill(i < pin.count ? Theme.ink : Color.clear)
                        .overlay(Circle().stroke(Theme.ink, lineWidth: 1.5))
                        .frame(width: 14, height: 14)
                }
            }

            ZStack {
                if busy { ProgressView() }
                else { Text(error ?? " ").font(.footnote).foregroundStyle(Theme.danger) }
            }
            .frame(height: 20)

            Spacer()

            KeypadView(
                onDigit: tap,
                onDelete: { if !pin.isEmpty { pin.removeLast() } },
                onBiometric: { Task { await useBiometrics() } }
            )
            .disabled(busy)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .background(Theme.paper)
    }

    private func tap(_ digit: String) {
        guard pin.count < 4 else { return }
        error = nil
        pin.append(digit)
        if pin.count == 4 {
            Task { await checkPin() }
        }
    }

    private func checkPin() async {
        busy = true
        let ok = await AuthService.verifyPin(pin)
        busy = false
        if ok {
            await complete()
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            error = "Wrong PIN"
            pin = ""
        }
    }

    private func useBiometrics() async {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else {
            error = "Face ID not available. Use your PIN."
            return
        }
        let ok = (try? await context.evaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            localizedReason: "Confirm payment"
        )) ?? false
        if ok { await complete() }
    }

    private func complete() async {
        busy = true
        do {
            try await onVerified()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            self.error = error.localizedDescription
            pin = ""
        }
        busy = false
    }
}
