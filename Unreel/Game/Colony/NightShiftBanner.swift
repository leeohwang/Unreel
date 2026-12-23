import SwiftUI

/// While the night shift is on: its pace, when it ends, and how many builders work it.
struct NightShiftBanner: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        if game.state.introDone, let night = game.state.nightNow(at: Date()) {
            let pace = HiveFormat.number(Balance.nightShiftMultiplier) + "x"
            let end = night.end.formatted(date: .omitted, time: .shortened)
            HiveBanner(symbol: "moon.stars.fill") {
                HStack(spacing: 10) {
                    Text(verbatim: pace)
                    Text(verbatim: end)
                    if night.builders > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: BeeRole.builder.symbol).foregroundStyle(BeeRole.builder.tint)
                            Text(verbatim: "\(night.builders)")
                        }
                    }
                }
                .monospacedDigit()
                .lineLimit(1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Night shift: \(pace) until \(end), \(night.builders) builders"))
        }
    }
}
