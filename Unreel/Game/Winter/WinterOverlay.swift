import SwiftUI
import UIKit

/// While the hive winters: how long it has been, how long the streak is still safe, and
/// the one thing to do. AppShell shows it over every game tab, under the tab strip, so
/// Instagram stays in reach.
struct WinterOverlay: View {
    @EnvironmentObject private var game: GameStore
    /// Over the hive the clustered bees stay in full view; the other tabs are dimmed.
    let isOverHive: Bool
    /// What the tab strip takes at the bottom.
    let bottomRoom: CGFloat

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(isOverHive ? 0 : 0.5)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            HStack(spacing: 10) {
                if let cluster = game.state.winterCluster { days(since: cluster.since) }
                if let safe = game.state.winterStreakSafeUntil, safe > Date() { streak(until: safe) }
                Button {
                    Task { await game.wakeFromWinter() }
                } label: {
                    Text("Wake").frame(minWidth: 90)
                }
                .buttonStyle(ChunkyButtonStyle(size: .large))
            }
            .padding(.horizontal, 12)
            .padding(.bottom, bottomRoom)
        }
        .dynamicTypeSize(.large)
        .onAppear { clearTheWay() }
    }

    private func days(since start: Date) -> some View {
        let days = WinterText.days(since: start)
        return GameChip {
            Image(systemName: "snowflake").foregroundStyle(GameUI.Palette.blue)
            Text(verbatim: "\(days)d")
        }
        .modifier(WinterDebugMenu())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Winter: \(days) days"))
    }

    private func streak(until safe: Date) -> some View {
        let left = GameTime.short(safe.timeIntervalSince(Date()))
        return GameChip {
            Image(systemName: "flame.fill").foregroundStyle(.orange)
            Text(verbatim: left)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Streak safe for \(left)"))
    }

    /// A hive can cluster while something is open or in the player's hand.
    private func clearTheWay() {
        let guide = HiveGuide.shared
        guide.openSheet = nil
        guide.setRearranging(false)
        guide.cancelPlacement(force: true)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// Welcome back: the days in the cluster, what became of the streak, and the nectar flow.
/// The morning report waits until this is closed (see AppShell).
struct WinterWakeCard: View {
    @EnvironmentObject private var game: GameStore
    let wake: WinterWake

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            VStack(spacing: 16) {
                HStack(alignment: .top, spacing: 10) {
                    fact("\(wake.days)d", Text("Days in winter")) {
                        Image(systemName: "snowflake").foregroundStyle(GameUI.Palette.blue)
                    }
                    // Without a streak there was nothing to keep.
                    if wake.streakWas > 0 {
                        fact(wake.streakKept ? "\(wake.streakWas)" : "0", wake.streakKept ? Text("Streak kept") : Text("Streak ended")) {
                            Image(systemName: "flame.fill").foregroundStyle(wake.streakKept ? Color.orange : GameUI.Palette.gray)
                        }
                    }
                    if let flow = wake.flow {
                        fact("x\(HiveFormat.number(1 + flow.bonus))", Text("Nectar flow"),
                             caption: GameTime.short(flow.until.timeIntervalSince(Date()))) {
                            ResourceIcon(resource: .nectar, size: 34)
                        }
                    }
                }
                Button { game.markWinterWakeSeen() } label: { Text("OK") }
                    .buttonStyle(ChunkyButtonStyle(size: .large, isWide: true))
            }
            .gamePanel(cornerRadius: 22, padding: 18)
            .frame(maxWidth: 380)
            .padding(16)
        }
        .dynamicTypeSize(.large)
        .accessibilityAddTraits(.isModal)
    }

    private func fact<Icon: View>(_ value: String, _ label: Text, caption: String? = nil,
                                  @ViewBuilder icon: () -> Icon) -> some View {
        VStack(spacing: 4) {
            icon()
                .font(.system(size: 30, weight: .heavy))
                .frame(height: 38)
            Text(verbatim: value).font(GameUI.font(26))
            if let caption { Text(verbatim: caption).font(GameUI.font(14)) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: caption.map { "\(value), \($0)" } ?? value))
    }
}

enum WinterText {
    /// Game days in the cluster so far, counted as `wakeFromWinter` counts them.
    static func days(since start: Date, now: Date = Date()) -> Int {
        max(0, GameState.days(from: GameState.day(of: start), to: GameState.day(of: now)))
    }
}

/// Debug builds only: hold the snowflake to let time pass while the hive winters, when
/// the hive's own menu is out of reach.
private struct WinterDebugMenu: ViewModifier {
    func body(content: Content) -> some View {
        #if DEBUG
        content.contextMenu {
            Button("Away 4 days") { GameStore.shared.debugAway(days: 4) }
            Button("Away 20 days") { GameStore.shared.debugAway(days: 20) }
        }
        #else
        content
        #endif
    }
}
