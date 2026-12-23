import SwiftUI

/// A cream panel for one part of the journal.
struct JournalCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .gamePanel()
            // The panel is cream in dark mode too, so what is on it stays dark.
            .environment(\.colorScheme, .light)
    }
}

/// A symbol, a short name and a value, as one line of a panel.
struct GameFactRow: View {
    let symbol: String
    let color: Color
    let title: Text
    let value: Text
    /// What VoiceOver says for the value, when that is a symbol.
    var spokenValue: Text?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(color)
                .frame(width: 30)
            title.font(GameUI.font(16))
            Spacer(minLength: 8)
            value.font(GameUI.font(16))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(spokenValue ?? value)
    }
}

/// A hammer and "2x": how fast builders work through the night after an on-time bedtime.
struct NightShiftBadge: View {
    var size: CGFloat = 16

    static var multiplier: String {
        Balance.nightShiftMultiplier.formatted(.number.precision(.fractionLength(0...2))) + "x"
    }

    var body: some View {
        HStack(spacing: size * 0.25) {
            Image(systemName: "hammer.fill").foregroundStyle(GameUI.Palette.header)
            Text(verbatim: NightShiftBadge.multiplier)
        }
        .font(GameUI.font(size))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Night shift: builders work at \(NightShiftBadge.multiplier) speed until morning"))
    }
}

extension View {
    /// A white box with a dark edge to type in.
    func journalField() -> some View {
        self
            .font(GameUI.font(16, weight: .semibold))
            .foregroundStyle(Art.ink)
            .padding(10)
            .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 2))
    }
}

/// Both answers of an entry. An answer left empty is skipped.
struct JournalAnswers: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !entry.wentWell.isEmpty {
                answer("hand.thumbsup.fill", GameUI.Palette.green, Text("What went well"), entry.wentWell)
            }
            if !entry.gotInTheWay.isEmpty {
                answer("exclamationmark.triangle.fill", GameUI.Palette.red, Text("What got in the way"), entry.gotInTheWay)
            }
        }
    }

    private func answer(_ symbol: String, _ color: Color, _ question: Text, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(color)
                .frame(width: 26)
                .accessibilityLabel(question)
            Text(verbatim: text)
                .font(GameUI.font(16, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A past day opened from the comb: its entry and its tasks.
struct JournalDayView: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.dismiss) private var dismiss
    let day: String

    var body: some View {
        // The game clears tasks after a month; entries stay.
        let tasks = game.state.tasks(on: day)
        VStack(spacing: 0) {
            GameHeader(title: Text(verbatim: JournalDates.title(day)), onClose: { dismiss() })
            ScrollView {
                HStack(alignment: .top, spacing: 14) {
                    if let entry = game.state.journalEntry(on: day) {
                        JournalCard {
                            JournalAnswers(entry: entry)
                        }
                    }
                    if !tasks.isEmpty {
                        JournalCard {
                            Text("Tasks").font(GameUI.font(18))
                            ForEach(tasks) { task in row(task) }
                        }
                    }
                }
                .padding(14)
            }
        }
        .background(GameBackdrop())
        .tint(TaskStyle.accent)
    }

    private func row(_ task: TaskItem) -> some View {
        HStack(spacing: 10) {
            Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(task.isDone ? GameUI.Palette.green : GameUI.Palette.gray)
                .accessibilityLabel(task.isDone ? Text("Done") : Text("Not done"))
            Text(verbatim: task.title).font(GameUI.font(16, weight: .bold))
            Spacer(minLength: 8)
            if task.isDone, task.nectarPaid > 0 {
                Amount(.nectar, task.nectarPaid).fixedSize()
            }
        }
        .accessibilityElement(children: .combine)
    }
}
