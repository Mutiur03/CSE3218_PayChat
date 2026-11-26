import SwiftUI
import UIKit

enum Theme {
    static let paper    = Color(light: 0xF1F3EE, dark: 0x0F1311)
    static let surface  = Color(light: 0xFFFFFF, dark: 0x1A201C)
    static let ink      = Color(light: 0x17211C, dark: 0xECF1EC)
    static let inkSoft  = Color(light: 0x5C685F, dark: 0x93A097)
    static let rule     = Color(light: 0xD9DED6, dark: 0x2B332E)
    static let gold     = Color(light: 0xF4B71F, dark: 0xF4B71F)
    static let onGold   = Color(light: 0x2A1F00, dark: 0x2A1F00)
    static let incoming = Color(light: 0x1E7A4F, dark: 0x5CC48E)
    static let danger   = Color(light: 0xB3402E, dark: 0xE2705D)
}

extension Color {
    init(light: UInt, dark: UInt) {
        self.init(UIColor { trait in
            UIColor(hex: trait.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Font {
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }
}

extension Int {
    var taka: String { "৳" + formatted() }
}

struct Hairline: View {
    var body: some View {
        Rectangle().fill(Theme.rule).frame(height: 1)
    }
}

struct PrimaryButton: ButtonStyle {
    var money = false
    var compact = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? .subheadline.weight(.semibold) : .headline)
            .foregroundStyle(money ? Theme.onGold : Theme.paper)
            .frame(maxWidth: .infinity)
            .padding(.vertical, compact ? 10 : 16)
            .background(money ? Theme.gold : Theme.ink, in: RoundedRectangle(cornerRadius: compact ? 10 : 14))
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.35)
    }
}

struct AvatarView: View {
    let name: String
    var photo: String? = nil
    var size: CGFloat = 44

    var body: some View {
        if let photo, let data = Data(base64Encoded: photo), let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
        } else {
            Text(String(name.prefix(1)).uppercased())
                .font(.system(size: size * 0.45, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.paper)
                .frame(width: size, height: size)
                .background(Theme.ink, in: Circle())
        }
    }
}

struct AccountMenu: View {
    let me: AppUser
    @EnvironmentObject var auth: AuthService

    var body: some View {
        Menu {
            Text(me.name)
            Button("Sign out", role: .destructive) { auth.signOut() }
        } label: {
            AvatarView(name: me.name, photo: me.photo, size: 40)
        }
        .accessibilityLabel("Account")
    }
}

extension View {
    func underlined() -> some View {
        padding(.vertical, 12).overlay(alignment: .bottom) { Hairline() }
    }
}
