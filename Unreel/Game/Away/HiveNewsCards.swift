import SwiftUI

/// The news that the welcome back and the morning report share: the events that are on, how
/// a wasp attack went, and a weekly goal that was met. Shows nothing when there is none.
/// Whoever shows it must end with `GameStore.closeNews()`, which marks these as told.
struct HiveNewsCards: View {
    @EnvironmentObject private var game: GameStore
    /// How many event cards fit side by side.
    let columns: Int

    var body: some View {
        let state = game.state
        let events = state.hiveEvents(now: Date())
        // The attack comes first, so its Watch button shows without scrolling.
        if let raid = state.raidToShow {
            VStack(spacing: 8) {
                NewsTitle(Text("Your hive was attacked"))
                AttackCard(raid: raid) {
                    // The hive plays a raid that wasn't seen as soon as nothing covers it.
                    Shell.shared.tab = .hive
                    game.closeNews(watchingRaid: true)
                }
                .frame(maxWidth: 400)
            }
        }
        if !events.isEmpty {
            VStack(spacing: 8) {
                NewsTitle(Text("Events"))
                let count = min(columns, events.count)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(maximum: 300), spacing: 10), count: count), spacing: 10) {
                    ForEach(events) { EventCard(event: $0) }
                }
            }
        }
        if let goal = state.goalToShow {
            VStack(spacing: 8) {
                NewsTitle(Text("Weekly goal met"))
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(GameUI.Palette.green)
                        .accessibilityHidden(true)
                    Text(verbatim: goal.kind.amount(goal.target)).font(GameUI.font(18))
                    Amount(.royalJelly, Double(goal.jelly), size: 20)
                    if let honey = goal.honey, honey > 0 { Amount(.honey, honey, size: 20) }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .gamePanel(cornerRadius: 14, padding: 10)
            }
        }
    }
}

/// A small heading over a group of news.
struct NewsTitle: View {
    let text: Text

    init(_ text: Text) { self.text = text }

    var body: some View {
        text
            .font(GameUI.font(15))
            .foregroundStyle(Art.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

/// An event with its picture and the time it has left.
private struct EventCard: View {
    let event: HiveEvent

    var body: some View {
        let left = GameTime.short(event.endsAt.timeIntervalSince(Date()))
        VStack(spacing: 0) {
            title
                .font(GameUI.font(16))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(.black.opacity(0.32))
            HStack(spacing: 8) {
                picture
                    .frame(width: 104, height: 64)
                    .background(LinearGradient(colors: [GameUI.Palette.panel, tint.opacity(0.55)], startPoint: .top, endPoint: .bottom))
                    .clipShape(EventFrame())
                    .overlay { EventFrame().stroke(GameUI.Palette.honey, lineWidth: 3) }
                VStack(alignment: .leading, spacing: 0) {
                    timeTitle.font(GameUI.font(13))
                    Text(verbatim: left).font(GameUI.font(21)).monospacedDigit()
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(.white)
        .gameOutline()
        .background {
            tint.overlay(LinearGradient(colors: [.black.opacity(0.12), .black.opacity(0.35)], startPoint: .top, endPoint: .bottom))
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 2.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(Text("\(timeTitle) \(left)"))
    }

    private var title: Text {
        switch event.kind {
        case .wasps(let count): return Text("\(count) wasps coming")
        case .nectarFlow(let times): return Text("Nectar x\(HiveFormat.number(times))")
        case .season(let bloom): return Text("\(bloom.name) season")
        }
    }

    private var timeTitle: Text {
        if case .wasps = event.kind { return Text("They land in") }
        return Text("Time left")
    }

    private var tint: Color {
        switch event.kind {
        case .wasps: return GameUI.Palette.red
        case .nectarFlow: return Art.Resource.honey.color
        case .season: return Color(red: 0.55, green: 0.36, blue: 0.78)
        }
    }

    @ViewBuilder
    private var picture: some View {
        switch event.kind {
        case .wasps:
            // Three of them, the nearest in front.
            ZStack {
                wasp(34).offset(x: 24, y: -14)
                wasp(40).offset(x: -30, y: -8)
                wasp(56).offset(x: 0, y: 6)
            }
        case .nectarFlow:
            HStack(spacing: -4) {
                BeePortrait(look: .forager, size: 60)
                ResourceIcon(resource: .nectar, size: 28)
            }
            .padding(.trailing, 10)
        case .season(let bloom):
            HStack(spacing: -10) {
                flower(bloom, 1)
                flower(bloom, 2)
            }
            .padding(.trailing, 8)
        }
    }

    private func wasp(_ size: CGFloat) -> some View {
        Image("wasp").resizable().scaledToFit().frame(width: size, height: size)
    }

    private func flower(_ bloom: Bloom, _ slot: Int) -> some View {
        Image("structure-decoration-\(bloom.key)-\(slot)").resizable().scaledToFit().frame(width: 50, height: 60)
    }
}

/// An event picture's outline: straight on the left, coming to a point on the right.
private struct EventFrame: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - 14, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX - 14, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// How a raid went, with a button to watch it on the hive.
private struct AttackCard: View {
    let raid: RaidOutcome
    let onWatch: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Image("wasp").resizable().scaledToFit().frame(width: 72, height: 72)
                    .grayscale(raid.drivenOff ? 1 : 0)
                    .opacity(raid.drivenOff ? 0.6 : 1)
                CountBadge(count: raid.wasps)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Wasps"))
            .accessibilityValue(Text(verbatim: "\(raid.wasps)"))
            VStack(alignment: .leading, spacing: 4) {
                (raid.drivenOff ? Text("Wasps driven off") : Text("Wasps got through"))
                    .font(GameUI.font(17))
                    .foregroundStyle(raid.drivenOff ? Color(red: 0.20, green: 0.48, blue: 0.10) : GameUI.Palette.red)
                HStack(spacing: 10) {
                    if raid.nectarLost > 0 {
                        HStack(spacing: 1) {
                            Text(verbatim: "-").font(GameUI.font(20))
                            Amount(.nectar, raid.nectarLost, isGain: false, size: 20)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: "-\(GameUI.whole(raid.nectarLost)) \(Art.Resource.nectar.name)"))
                    }
                    if raid.honeyWon > 0 { Amount(.honey, raid.honeyWon, size: 20) }
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Button(action: onWatch) { Label("Watch", systemImage: "play.fill") }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, size: .small))
        }
        .gamePanel(cornerRadius: 14, padding: 10)
    }
}
