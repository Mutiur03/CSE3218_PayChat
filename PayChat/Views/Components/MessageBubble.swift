import SwiftUI

struct MessageBubble: View {
    let message: Message
    let isMine: Bool
    let otherName: String
    var status: DeliveryStatus? = nil
    let onPay: () -> Void
    let onDecline: () -> Void
    var onEdit: (() -> Void)? = nil
    var onUnsend: (() -> Void)? = nil

    var body: some View {
        HStack {
            if isMine { Spacer(minLength: 56) }
            VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
                switch message.type {
                case .text: textBubble
                case .payment: paymentSlip
                case .request: requestSlip
                }
                if let status { StatusLine(status: status, time: time) }
            }
            if !isMine { Spacer(minLength: 56) }
        }
    }

    private var amount: String { (message.amount ?? 0).taka }
    private var time: String { message.createdAt.formatted(date: .omitted, time: .shortened) }
    private var firstName: String { otherName.split(separator: " ").first.map(String.init) ?? otherName }

    private var bubbleShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: 18,
            bottomLeadingRadius: isMine ? 18 : 4,
            bottomTrailingRadius: isMine ? 4 : 18,
            topTrailingRadius: 18
        )
    }

    @ViewBuilder
    private var textBubble: some View {
        if message.unsent == true {
            Text(isMine ? "You unsent a message" : "\(firstName) unsent a message")
                .font(.footnote)
                .italic()
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .overlay(bubbleShape.stroke(Theme.rule, lineWidth: 1))
        } else {
            VStack(alignment: isMine ? .trailing : .leading, spacing: 2) {
                Text(message.text)
                if message.edited == true {
                    Text("Edited").font(.caption2).opacity(0.6)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(isMine ? Theme.paper : Theme.ink)
            .background(isMine ? Theme.ink : Theme.surface, in: bubbleShape)
            .overlay { if !isMine { bubbleShape.stroke(Theme.rule, lineWidth: 1) } }
            .contextMenu {
                if let onEdit, let onUnsend {
                    Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
                    Button(role: .destructive, action: onUnsend) {
                        Label("Unsend", systemImage: "arrow.uturn.backward")
                    }
                }
            }
        }
    }

    private var paymentSlip: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(isMine ? "You paid \(firstName)" : "\(firstName) paid you")
                    .font(.footnote.weight(.medium))
                Text(amount)
                    .font(Font.display(38).monospacedDigit())
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)

            PerforatedRule()

            HStack {
                Text(message.text.isEmpty ? "Payment" : message.text).lineLimit(1)
                Spacer(minLength: 8)
                Text(time)
            }
            .font(.footnote)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .foregroundStyle(Theme.onGold)
        .frame(width: 244)
        .background(Theme.gold, in: RoundedRectangle(cornerRadius: 18))
    }

    private var requestSlip: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(isMine ? "You asked \(firstName) for" : "\(firstName) is asking for")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.inkSoft)
                Text(amount)
                    .font(Font.display(38).monospacedDigit())
                if !message.text.isEmpty {
                    Text(message.text)
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)

            PerforatedRule()

            requestFooter
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
        }
        .foregroundStyle(Theme.ink)
        .frame(width: 244)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 18).fill(Theme.surface)
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(Theme.gold, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
            }
        }
    }

    @ViewBuilder
    private var requestFooter: some View {
        switch message.status ?? .pending {
        case .pending:
            if isMine {
                Text("Waiting for \(firstName)")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
            } else {
                HStack(spacing: 14) {
                    Button("Decline", action: onDecline)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.inkSoft)
                    Button("Pay \(amount)", action: onPay)
                        .buttonStyle(PrimaryButton(money: true, compact: true))
                }
            }
        case .paid:
            Label("Paid", systemImage: "checkmark")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.incoming)
        case .declined:
            Text("Declined")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.danger)
        }
    }
}

struct StatusLine: View {
    let status: DeliveryStatus
    let time: String

    var body: some View {
        HStack(spacing: 4) {
            Text(time)
            icon
        }
        .font(.caption2)
        .foregroundStyle(Theme.inkSoft)
        .padding(.horizontal, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(time), \(label)")
    }

    private var label: String {
        switch status {
        case .sending: "Sending"
        case .sent: "Sent"
        case .delivered: "Delivered"
        case .seen: "Seen"
        }
    }

    @ViewBuilder
    private var icon: some View {
        switch status {
        case .sending:
            Image(systemName: "clock")
        case .sent:
            Image(systemName: "checkmark").fontWeight(.semibold)
        case .delivered, .seen:
            HStack(spacing: -5) {
                Image(systemName: "checkmark")
                Image(systemName: "checkmark")
            }
            .fontWeight(.semibold)
            .foregroundStyle(status == .seen ? Theme.incoming : Theme.inkSoft)
        }
    }
}

struct PerforatedRule: View {
    var body: some View {
        ZStack {
            DashedLine()
                .stroke(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                .opacity(0.45)
                .frame(height: 1)
                .padding(.horizontal, 14)
            HStack {
                Circle().fill(Theme.paper).frame(width: 18, height: 18).offset(x: -9)
                Spacer()
                Circle().fill(Theme.paper).frame(width: 18, height: 18).offset(x: 9)
            }
        }
        .frame(height: 18)
    }
}

struct DashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}
