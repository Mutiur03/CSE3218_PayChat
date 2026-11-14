import SwiftUI

struct WalletView: View {
    let me: AppUser
    @EnvironmentObject var auth: AuthService
    @StateObject private var store = TxnStore()
    @State private var showRecharge = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header

                    Text("Balance")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                        .padding(.top, 28)
                    Text(me.balance.taka)
                        .font(Font.display(64).monospacedDigit())
                        .contentTransition(.numericText())
                        .animation(.default, value: me.balance)
                    Text("Demo money, not real.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSoft)
                        .padding(.top, 2)

                    Button {
                        showRecharge = true
                    } label: {
                        Label("Recharge", systemImage: "plus.circle.fill")
                            .font(.body.weight(.semibold))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                            .background(Theme.gold, in: Capsule())
                            .foregroundStyle(Theme.onGold)
                    }
                    .padding(.top, 20)

                    Text("Activity")
                        .font(.headline)
                        .padding(.top, 40)
                        .padding(.bottom, 8)
                    Hairline()

                    if store.txns.isEmpty {
                        Text("Nothing yet. Send or request money from any chat.")
                            .foregroundStyle(Theme.inkSoft)
                            .padding(.top, 16)
                    }
                    ForEach(store.txns) { tx in
                        TxnRow(tx: tx, myId: me.id ?? "")
                        Hairline()
                    }
                }
                .padding(.horizontal, 24)
            }
            .background(Theme.paper)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { if let id = me.id { store.start(uid: id) } }
            .sheet(isPresented: $showRecharge) {
                RechargeSheet(me: me)
                    .presentationDetents([.large])
            }
        }
    }

    private var header: some View {
        HStack {
            Text("Wallet").font(Font.display(34))
            Spacer()
            Menu {
                Text(me.email)
                Button("Sign out", role: .destructive) { auth.signOut() }
            } label: {
                AvatarView(name: me.name, size: 40)
            }
            .accessibilityLabel("Account")
        }
        .padding(.top, 8)
    }
}

struct TxnRow: View {
    let tx: Txn
    let myId: String

    private var sent: Bool { tx.from == myId && !tx.isRecharge }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(tx.isRecharge ? "Recharge" : sent ? "To \(tx.toName)" : "From \(tx.fromName)")
                    .font(.body.weight(.medium))
                Text(tx.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            Text((sent ? "−" : "+") + tx.amount.taka)
                .font(Font.display(20).monospacedDigit())
                .foregroundStyle(sent ? Theme.ink : Theme.incoming)
        }
        .padding(.vertical, 14)
    }
}
