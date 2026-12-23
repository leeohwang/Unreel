import SwiftUI

/// Colors shared by the Today and Journal screens, for light and dark mode.
enum TaskStyle {
    static let accent = Art.Resource.honey.color

    static func background(_ scheme: ColorScheme) -> Color { scheme == .dark ? Art.combDark : Art.comb }
    static func text(_ scheme: ColorScheme) -> Color { scheme == .dark ? Art.comb : Art.ink }
    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.75)
    }
}

/// A filled honey-colored button, readable in both color schemes.
struct HoneyButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(Art.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(TaskStyle.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
    }
}
