import SwiftUI

/// A rounded card on the comb background.
struct JournalCard<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(TaskStyle.card(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Both answers of an entry. An answer left empty is skipped.
struct JournalAnswers: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !entry.wentWell.isEmpty {
                answer(Text("What went well"), entry.wentWell)
            }
            if !entry.gotInTheWay.isEmpty {
                answer(Text("What got in the way"), entry.gotInTheWay)
            }
        }
    }

    private func answer(_ title: Text, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            title.font(.caption).foregroundStyle(.secondary)
            Text(text)
        }
    }
}

/// A past day opened from the comb: its entry and its tasks.
struct JournalDayView: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    let day: String

    var body: some View {
        let tasks = game.state.tasks(on: day)
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let entry = game.state.journalEntry(on: day) {
                        JournalCard {
                            JournalAnswers(entry: entry)
                            Text("Sealed at \(JournalDates.time(entry.sealedAt))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    JournalCard {
                        Text("Tasks that day").font(.headline)
                        if tasks.isEmpty {
                            // The game clears tasks after a month; entries stay.
                            if GameState.days(from: day, to: game.today) > 31 {
                                Text("Tasks are kept for about a month, so this day's list is no longer here.")
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("There were no tasks on this day.").foregroundStyle(.secondary)
                            }
                        }
                        ForEach(tasks) { task in
                            HStack(spacing: 10) {
                                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(task.isDone ? TaskStyle.accent : Color.secondary)
                                    .accessibilityLabel(task.isDone ? Text("Done") : Text("Not done"))
                                Text(task.title)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                .padding()
            }
            .background(TaskStyle.background(scheme).ignoresSafeArea())
            .navigationTitle(Text(JournalDates.title(day)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(TaskStyle.accent)
    }
}
