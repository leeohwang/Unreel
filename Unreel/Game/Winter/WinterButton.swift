import SwiftUI

/// Turns winter on, from the hive's settings. It asks once, because the hive stops.
struct WinterButton: View {
    @EnvironmentObject private var game: GameStore
    @State private var isAsking = false
    /// Called once the hive winters.
    let onStart: () -> Void

    var body: some View {
        switch game.winterBlock {
        case .introRunning?, .alreadyOn?:
            EmptyView()
        case .resting(let ready)?:
            let left = GameTime.short(ready.timeIntervalSince(Date()))
            Button {} label: { Label { Text(verbatim: left) } icon: { Image(systemName: "snowflake") } }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, isWide: true))
                .disabled(true)
                .accessibilityLabel(Text("Winter, ready in \(left)"))
        case nil:
            if isAsking { question } else {
                Button { isAsking = true } label: { Label("Winter", systemImage: "snowflake") }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, isWide: true))
            }
        }
    }

    private var question: some View {
        let days = Int(Balance.winterStreakFreeze / 86400)
        return JournalCard {
            Text("Pause the hive? Streak safe for \(days) days.")
                .font(GameUI.font(16))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button { isAsking = false } label: { Image(systemName: "xmark") }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.red))
                    .accessibilityLabel(Text("Cancel"))
                Button {
                    if game.startWinter() == nil { onStart() } else { isAsking = false }
                } label: {
                    Label("Winter", systemImage: "snowflake")
                }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, isWide: true))
            }
        }
    }
}
