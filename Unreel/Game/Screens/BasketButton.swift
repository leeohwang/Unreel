import SwiftUI

/// The daily basket on the hive screen: how full it is, and once full a tap opens it.
struct BasketButton: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// What the player just took out, while its sheet shows.
    @State private var taken: BasketReward?
    @State private var isOpen = false

    var body: some View {
        let state = game.state
        if state.introDone, state.basket != nil {
            let isReady = state.basketReady
            TileButton(title: nil, color: isReady ? GameUI.Palette.green : GameUI.Palette.tile, side: 46, action: open) {
                VStack(spacing: 0) {
                    Image(systemName: state.basketOpened ? "checkmark" : "basket.fill")
                        .font(.system(size: 18, weight: .heavy))
                    if !state.basketOpened {
                        Text(verbatim: "\(state.basketFill)/\(Balance.basketSize)").font(GameUI.font(11)).monospacedDigit()
                    }
                }
                .foregroundStyle(isReady ? .white : GameUI.Palette.edge)
            }
            .overlay(alignment: .topTrailing) {
                if isReady { CountBadge(count: 1).offset(x: 6, y: -6).allowsHitTesting(false).accessibilityHidden(true) }
            }
            .phaseAnimator([false, true], trigger: isReady) { view, big in
                view.scaleEffect(big && isReady && !reduceMotion ? 1.15 : 1)
            }
            .accessibilityLabel(Text("Daily basket"))
            .accessibilityValue(state.basketOpened ? Text("Opened") : Text("\(state.basketFill) of \(Balance.basketSize)"))
            // The morning report and the welcome back need the screen to themselves.
            .onChange(of: game.hasNews) { _, hasNews in if hasNews { isOpen = false } }
            .sheet(isPresented: $isOpen, onDismiss: { taken = nil }) {
                BasketSheet(taken: taken)
                    .environmentObject(game)
                    .presentationDetents([.medium, .large])
            }
        }
    }

    private func open() {
        // A full basket opens with this one tap. Without room for its honey the sheet says so.
        taken = game.openBasket()
        isOpen = true
    }
}

/// What is in the basket and what fills it.
private struct BasketSheet: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    let taken: BasketReward?

    var body: some View {
        let state = game.state
        let reward = taken ?? state.basketReward
        VStack(spacing: 0) {
            GameHeader(title: Text("Daily basket")) { dismiss() }
            ScrollView {
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 12) {
                        HStack(spacing: 14) {
                            if reward.honey >= 1 { Amount(.honey, reward.honey, size: 26) }
                            if reward.pollen >= 1 { Amount(.pollen, reward.pollen, size: 26) }
                            if reward.royalJelly > 0 { Amount(.royalJelly, Double(reward.royalJelly), size: 26) }
                        }
                        // The next one with royal jelly in it.
                        if state.basketDaysToJelly > 0 {
                            HStack(spacing: 6) {
                                Image(systemName: "flame.fill").foregroundStyle(.orange)
                                Text("\(state.basketDaysToJelly)d")
                                Image(systemName: "arrow.right").font(.system(size: 12, weight: .heavy))
                                Amount(.royalJelly, 1, size: 17)
                            }
                            .font(GameUI.font(17))
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text("Royal jelly in \(state.basketDaysToJelly) days of your streak"))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .gamePanel()

                    VStack(spacing: 12) {
                        if state.basketOpened {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 44, weight: .black)).foregroundStyle(GameUI.Palette.green)
                                .accessibilityLabel(Text("Opened"))
                            HStack(spacing: 6) {
                                Image(systemName: "basket.fill")
                                Text(verbatim: GameTime.short(GameState.dayEnd(of: Date()).timeIntervalSinceNow)).monospacedDigit()
                            }
                            .font(GameUI.font(17))
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text("Next basket in \(GameTime.short(GameState.dayEnd(of: Date()).timeIntervalSinceNow))"))
                        } else {
                            slots(state.basketFill)
                            if state.basketReady {
                                // It is full but its honey has nowhere to go.
                                Text("Honey Stores full").font(GameUI.font(16)).foregroundStyle(GameUI.Palette.red)
                            } else {
                                HStack(spacing: 8) {
                                    go(Text("Today"), "checklist", to: .today)
                                    if state.journalEntry(on: game.today) == nil { go(Text("Journal"), "book.closed.fill", to: .journal) }
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .gamePanel()
                }
                // Two panels of one height.
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
        .background(GameUI.Palette.panel.ignoresSafeArea())
    }

    /// One mark for each thing done today.
    private func slots(_ fill: Int) -> some View {
        HStack(spacing: 10) {
            ForEach(0..<Balance.basketSize, id: \.self) { i in
                Image(systemName: i < fill ? "checkmark.circle.fill" : "circle.dashed")
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundStyle(i < fill ? GameUI.Palette.green : GameUI.Palette.gray)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(fill) of \(Balance.basketSize) done today"))
    }

    private func go(_ title: Text, _ symbol: String, to tab: Shell.Tab) -> some View {
        Button {
            dismiss()
            Shell.shared.tab = tab
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).accessibilityHidden(true)
                title
            }
        }
        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey, size: .small, isWide: true))
    }
}
