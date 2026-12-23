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

/// The wide honey-colored button. Looks like `ChunkyButtonStyle`, but its words may take two lines.
struct HoneyButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let lip: CGFloat = 4
        let pressed = configuration.isPressed
        return configuration.label
            .font(GameUI.font(18))
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            .gameOutline()
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .background {
                ChunkySlab(color: isEnabled ? GameUI.Palette.honey : GameUI.Palette.gray,
                           radius: 14, lip: lip, isPressed: pressed)
            }
            .offset(y: pressed ? lip - 1 : 0)
            .padding(.bottom, lip)
            .opacity(isEnabled ? 1 : 0.75)
            .animation(.easeOut(duration: 0.08), value: pressed)
    }
}

extension View {
    /// A card in the task list, without any of the system list's own look.
    func taskCard() -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .gamePanel(cornerRadius: 16, padding: 12)
            // The cards are cream by day and by night.
            .environment(\.colorScheme, .light)
            .taskListRow()
    }

    /// Clears the system look of a list row.
    func taskListRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 5, leading: 14, bottom: 5, trailing: 14))
    }
}
