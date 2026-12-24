import SwiftUI

/// The weekly goal: three sizes to pick from, then its progress.
struct GoalSheet: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let now = Date()
        let state = game.state
        let kind = state.week?.goal?.kind ?? GameState.goalKind(inWeekOf: now)
        VStack(spacing: 0) {
            GameHeader(title: Text(kind.title)) { dismiss() }
            ScrollView {
                Group {
                    if let goal = state.week?.goal {
                        HStack(alignment: .top, spacing: 12) {
                            if goal.isMet {
                                earned(goal)
                            } else {
                                progress(goal, done: state.goalProgress(now: now))
                            }
                            week(goal, state, now: now)
                        }
                        // Two panels of one height.
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        HStack(alignment: .top, spacing: 10) {
                            ForEach(state.goalOffers(now: now)) { offer in offerButton(offer) }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
        .background(GameUI.Palette.panel.ignoresSafeArea())
    }

    private func offerButton(_ offer: GoalOffer) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: offer.kind.amount(offer.target)).font(GameUI.font(17))
            reward(jelly: offer.jelly, honey: offer.honey, size: 20)
            Button { game.pickGoal(offer.size) } label: { Text(offer.size.name) }
                .buttonStyle(ChunkyButtonStyle(color: color(offer.size), size: .small, isWide: true))
                .disabled(!offer.reachable)
        }
        .frame(maxWidth: .infinity)
        .gamePanel(padding: 10)
        .opacity(offer.reachable ? 1 : 0.55)
        .accessibilityElement(children: .combine)
    }

    private func color(_ size: GoalSize) -> Color {
        switch size {
        case .small: return GameUI.Palette.green
        case .medium: return GameUI.Palette.blue
        case .large: return GameUI.Palette.honey
        }
    }

    private func reward(jelly: Int, honey: Double, size: CGFloat) -> some View {
        HStack(spacing: size * 0.6) {
            Amount(.royalJelly, Double(jelly), size: size)
            if honey > 0 { Amount(.honey, honey, size: size) }
        }
    }

    // MARK: Left: the goal

    /// On the way: what is counted, how far it has come, and what it pays.
    private func progress(_ goal: WeeklyGoal, done: Int) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                Image(systemName: symbol(goal.kind))
                    .font(.system(size: 38, weight: .black))
                    .foregroundStyle(GameUI.Palette.header)
                    .accessibilityLabel(Text("Weekly goal"))
                Text(verbatim: "\(done)/\(goal.target)").font(GameUI.font(38)).monospacedDigit()
            }
            GameProgressBar(share: Double(done) / Double(max(goal.target, 1)), color: Art.Resource.royalJelly.color, height: 22)
            reward(jelly: goal.jelly, honey: goal.honey ?? 0, size: 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .gamePanel()
    }

    /// Met: what it paid, large.
    private func earned(_ goal: WeeklyGoal) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 54, weight: .black))
                .foregroundStyle(GameUI.Palette.green)
                .accessibilityLabel(Text("Goal met"))
            reward(jelly: goal.jelly, honey: goal.honey ?? 0, size: 36)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .gamePanel()
    }

    private func symbol(_ kind: WeeklyGoalKind) -> String {
        switch kind {
        case .tasks: return "checklist"
        case .steadyDays: return "sunrise.fill"
        case .journal: return "book.closed.fill"
        }
    }

    // MARK: Right: the week

    /// The seven days, the time to the next Monday, and the totals since the hive began.
    private func week(_ goal: WeeklyGoal, _ state: GameState, now: Date) -> some View {
        let days = GameState.weekDays(of: now)
        let left = GameTime.short(GameState.weekEnd(of: now).timeIntervalSince(now))
        return VStack(spacing: 14) {
            HStack(spacing: 4) {
                ForEach(Array(days.enumerated()), id: \.offset) { item in
                    dayDot(index: item.offset, count: count(goal.kind, on: item.element, state),
                           isToday: item.element == game.today, showsCount: goal.kind == .tasks)
                }
            }
            HStack(spacing: 8) {
                GameChip {
                    // Time left for this goal, or until the next one.
                    Image(systemName: goal.isMet ? "target" : "hourglass")
                    Text(verbatim: left).monospacedDigit()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(goal.isMet ? Text("Next goal in \(left)") : Text("\(left) left"))
                tally("checkmark.seal.fill", GameUI.Palette.green, state.week?.goalsMet ?? 0, Text("Goals met"))
                tally("shield.fill", Art.color(.guardPost), state.week?.raidsDrivenOff ?? 0, Text("Raids driven off"))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .gamePanel()
    }

    /// What `day` added to the goal's count.
    private func count(_ kind: WeeklyGoalKind, on day: String, _ state: GameState) -> Int {
        switch kind {
        case .tasks:
            return state.tasks.filter { $0.isDone && $0.day == day }.count
        case .steadyDays:
            if state.week?.steadyDays.contains(day) == true { return 1 }
            guard let vigor = state.vigor, vigor.day == day else { return 0 }
            return vigor.level >= .steady ? 1 : 0
        case .journal:
            return state.journal.contains { $0.day == day } ? 1 : 0
        }
    }

    private func dayDot(index: Int, count: Int, isToday: Bool, showsCount: Bool) -> some View {
        // The calendar's list starts on Sunday, the hive's week on Monday.
        let calendar = Calendar.current
        let letter = calendar.veryShortStandaloneWeekdaySymbols[(index + 1) % 7]
        let name = calendar.standaloneWeekdaySymbols[(index + 1) % 7]
        return VStack(spacing: 4) {
            Text(verbatim: letter)
                .font(GameUI.font(13))
                .foregroundStyle(isToday ? Art.ink : GameUI.Palette.header)
            ZStack {
                Circle().fill(count > 0 ? GameUI.Palette.green : GameUI.Palette.tile)
                Circle().strokeBorder(isToday ? GameUI.Palette.honey : GameUI.Palette.edge, lineWidth: isToday ? 4 : 2)
                if count > 0 {
                    Group {
                        if showsCount {
                            Text(verbatim: "\(count)").font(GameUI.font(15)).minimumScaleFactor(0.6)
                        } else {
                            Image(systemName: "checkmark").font(.system(size: 14, weight: .black))
                        }
                    }
                    .foregroundStyle(.white)
                    .gameOutline()
                }
            }
            .frame(width: 34, height: 34)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(Text(verbatim: "\(count)"))
    }

    private func tally(_ symbol: String, _ tint: Color, _ value: Int, _ label: Text) -> some View {
        GameChip {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(verbatim: "\(value)").monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: "\(value)"))
    }
}
