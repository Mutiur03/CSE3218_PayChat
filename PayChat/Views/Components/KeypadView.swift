import SwiftUI
import UIKit

struct KeypadView: View {
    let onDigit: (String) -> Void
    let onDelete: () -> Void
    var onBiometric: (() -> Void)? = nil
    var biometricIcon = "faceid"

    private let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(row, id: \.self) { digit($0) }
                }
            }
            HStack(spacing: 0) {
                if let onBiometric {
                    key({ Image(systemName: biometricIcon).font(.title2) }, action: onBiometric)
                        .accessibilityLabel(biometricIcon == "touchid" ? "Use Touch ID" : "Use Face ID")
                } else {
                    Color.clear.frame(maxWidth: .infinity, minHeight: 60)
                }
                digit("0")
                key({ Image(systemName: "delete.left").font(.title3) }, action: onDelete)
            }
        }
    }

    private func digit(_ d: String) -> some View {
        key({ Text(d).font(.system(size: 30)) }, action: { onDigit(d) })
    }

    private func key<Content: View>(_ label: () -> Content, action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            label()
                .frame(maxWidth: .infinity, minHeight: 60)
                .contentShape(Rectangle())
        }
        .foregroundStyle(Theme.ink)
    }
}
