import SwiftUI
import UIKit
import LocalAuthentication

struct PinPadView: View {
    let title: String
    let onVerified: @MainActor () async throws -> Void

    @State private var pin = ""
    @State private var error: String?
    @State private var busy = false
    @FocusState private var focused: Bool
    @State private var biometry = LAContext.availableBiometry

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

            if biometry != .none {
                Button { Task { await useBiometrics() } } label: {
                    Label("Use \(biometryName)", systemImage: biometry == .touchID ? "touchid" : "faceid")
                        .font(.subheadline.weight(.semibold))
                }
                .disabled(busy)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .background(Theme.paper)
        .overlay {
            TextField("", text: $pin)
                .keyboardType(.numberPad)
                .focused($focused)
                .opacity(0.011)
                .frame(width: 1, height: 1)
                .accessibilityLabel("Payment PIN")
        }
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .task { focused = true }
        .onChange(of: pin) {
            let digits = String(pin.filter(\.isNumber).prefix(4))
            if digits != pin { pin = digits; return }
            if !pin.isEmpty { error = nil }
            if pin.count == 4 && !busy { Task { await checkPin() } }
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

    private var biometryName: String { biometry == .touchID ? "Touch ID" : "Face ID" }

    private func useBiometrics() async {
        error = nil
        let context = LAContext()
        context.localizedFallbackTitle = "Use PIN"
        var policyError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &policyError) else {
            error = message(for: policyError.map { LAError(_nsError: $0) })
            return
        }
        do {
            if try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                                localizedReason: title) {
                await complete()
            }
        } catch let laError as LAError {
            if let text = message(for: laError) {
                UINotificationFeedbackGenerator().notificationOccurred(.error)
                error = text
            }
        } catch {
            self.error = "\(biometryName) failed. Use your PIN."
        }
    }

    private func message(for laError: LAError?) -> String? {
        switch laError?.code {
        case .userCancel, .systemCancel, .appCancel, .userFallback:
            return nil
        case .authenticationFailed:
            return "\(biometryName) didn't match. Try again or use your PIN."
        case .biometryLockout:
            return "\(biometryName) is locked. Use your PIN."
        case .biometryNotEnrolled:
            return "\(biometryName) isn't set up on this device. Use your PIN."
        case .biometryNotAvailable:
            return "\(biometryName) is turned off for PayChat in Settings. Use your PIN."
        default:
            return "\(biometryName) not available. Use your PIN."
        }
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

extension LAContext {
    static var availableBiometry: LABiometryType {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        return context.biometryType
    }
}
