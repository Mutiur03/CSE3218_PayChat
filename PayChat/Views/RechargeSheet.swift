import SwiftUI

// Step 1: pick an amount. Step 2: PIN or Face ID, then top up.
struct RechargeSheet: View {
    let me: AppUser

    @Environment(\.dismiss) private var dismiss
    @State private var amount = 500
    @State private var askPin = false

    private let presets = [100, 500, 1000, 2000, PaymentService.maxRecharge]

    var body: some View {
        NavigationStack {
            Group {
                if askPin {
                    PinPadView(title: "Recharge \(amount.taka)") {
                        try await PaymentService.recharge(amount: amount, me: me)
                        dismiss()
                    }
                } else {
                    picker
                }
            }
            .background(Theme.paper)
            .navigationTitle("Recharge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var picker: some View {
        VStack(spacing: 0) {
            Text(amount.taka)
                .font(Font.display(64).monospacedDigit())
                .contentTransition(.numericText())
                .animation(.default, value: amount)
                .padding(.top, 32)

            Text("Balance after: \((me.balance + amount).taka)")
                .font(.footnote)
                .foregroundStyle(Theme.inkSoft)
                .padding(.top, 4)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 12) {
                ForEach(presets, id: \.self) { value in
                    Button {
                        amount = value
                    } label: {
                        Text(value.taka)
                            .font(.body.weight(.medium).monospacedDigit())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(value == amount ? Theme.ink : Theme.surface,
                                        in: RoundedRectangle(cornerRadius: 12))
                            .foregroundStyle(value == amount ? Theme.paper : Theme.ink)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 32)

            Spacer()

            Text("Demo money, not real. Up to \(PaymentService.maxRecharge.taka) per recharge.")
                .font(.footnote)
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.bottom, 12)

            Button {
                askPin = true
            } label: {
                Text("Continue")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Theme.gold, in: Capsule())
                    .foregroundStyle(Theme.onGold)
            }
            .padding(.bottom, 16)
        }
        .padding(.horizontal, 24)
    }
}
