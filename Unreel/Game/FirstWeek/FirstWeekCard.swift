import SwiftUI

/// The first week on the hive screen: a chip that says which day it is, and the card it
/// opens with all seven days. It also starts the day's lesson when the hive is free.
///
/// It keeps its own state, so the hive screen only has to place it.
struct FirstWeekChip: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var director = FirstWeekDirector.shared
    /// Whether the hive is in front with nothing over it.
    let canShow: Bool

    @State private var isOpen = false

    var body: some View {
        let state = game.state
        Group {
            if let week = state.firstWeek, !week.isFinished, state.introDone {
                Button { isOpen = true } label: {
                    GameChip {
                        Image(systemName: "calendar").foregroundStyle(GameUI.Palette.honey)
                        Text(verbatim: "\(week.day.rawValue)/\(FirstWeekDay.allCases.count)").monospacedDigit()
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("First week: day \(week.day.rawValue) of \(FirstWeekDay.allCases.count)"))
            }
        }
        .fixedSize()
        .onChange(of: canShow, initial: true) { _, _ in showLesson() }
        .onChange(of: state.firstWeekLesson) { _, _ in showLesson() }
        .onChange(of: state.raidToShow?.id) { _, _ in showLesson() }
        .sheet(isPresented: $isOpen) {
            FirstWeekCard { day in
                isOpen = false
                Task {
                    // After the sheet has gone.
                    try? await Task.sleep(nanoseconds: 450_000_000)
                    director.replay(day)
                }
            }
            .environmentObject(game)
            .presentationDetents([.medium, .large])
        }
    }

    private func showLesson() {
        guard canShow, !isOpen, game.state.firstWeekLesson != nil else { return }
        Task {
            // Let the hive settle first, and let a morning report or a raid take its turn.
            // The director checks again that nothing else has come up meanwhile.
            try? await Task.sleep(nanoseconds: 700_000_000)
            director.showIfDue()
        }
    }
}

/// Seven days in a row: the ones behind (tap to hear Hunee again), today, and what is still locked.
struct FirstWeekCard: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    let onReplay: (FirstWeekDay) -> Void

    var body: some View {
        VStack(spacing: 0) {
            GameHeader(title: Text(verbatim: FirstWeekScript.cardTitle)) { dismiss() }
            ScrollView {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(FirstWeekDay.allCases, id: \.rawValue) { day in tile(day) }
                }
                .padding(16)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
        .background(GameUI.Palette.panel.ignoresSafeArea())
    }

    private enum Status { case done, today, next, locked }

    private func status(_ day: FirstWeekDay) -> Status {
        guard let week = game.state.firstWeek else { return .done }
        if week.hasOpened(day) { return day == week.day ? .today : .done }
        // Tomorrow's is shown, as something to come back for.
        return day.rawValue == week.day.rawValue + 1 && week.hasSeen(week.day) ? .next : .locked
    }

    private func tile(_ day: FirstWeekDay) -> some View {
        let status = status(day)
        let isOpen = status == .done || status == .today
        let canReplay = game.state.firstWeek?.hasSeen(day) ?? false
        return Button { onReplay(day) } label: {
            VStack(spacing: 6) {
                Text(verbatim: "\(day.rawValue)").font(GameUI.font(15)).foregroundStyle(GameUI.Palette.header)
                Image(systemName: status == .locked ? "lock.fill" : FirstWeekScript.symbol(day))
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(isOpen ? GameUI.Palette.edge : GameUI.Palette.gray)
                    .frame(height: 30)
                Text(verbatim: status == .locked ? "?" : FirstWeekScript.title(day))
                    .font(GameUI.font(12)).lineLimit(1).minimumScaleFactor(0.6)
                    .foregroundStyle(isOpen ? GameUI.Palette.edge : GameUI.Palette.gray)
            }
            .frame(maxWidth: .infinity)
            .gamePanel(cornerRadius: 14, padding: 8)
            .overlay(alignment: .topTrailing) { mark(status).offset(x: 4, y: -5) }
            .overlay {
                if status == .today {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(GameUI.Palette.honey, lineWidth: 4)
                }
            }
        }
        .buttonStyle(GameRowStyle())
        .disabled(!isOpen || !canReplay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(day, status))
    }

    @ViewBuilder
    private func mark(_ status: Status) -> some View {
        switch status {
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18, weight: .black))
                .foregroundStyle(.white, GameUI.Palette.green)
        case .next:
            Image(systemName: "lock.fill")
                .font(.system(size: 11, weight: .black))
                .foregroundStyle(.white)
                .padding(4)
                .background(Circle().fill(GameUI.Palette.gray))
        case .today, .locked:
            EmptyView()
        }
    }

    private func label(_ day: FirstWeekDay, _ status: Status) -> Text {
        switch status {
        case .done: return Text("Day \(day.rawValue), \(FirstWeekScript.title(day)), done")
        case .today: return Text("Day \(day.rawValue), \(FirstWeekScript.title(day)), today")
        case .next: return Text("Day \(day.rawValue), \(FirstWeekScript.title(day)), next")
        case .locked: return Text("Day \(day.rawValue), locked")
        }
    }
}
