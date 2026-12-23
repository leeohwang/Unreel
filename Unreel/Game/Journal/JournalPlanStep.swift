import SwiftUI

/// Step two of the evening journal: what tomorrow looks like.
struct JournalPlanStep: View {
    @EnvironmentObject var game: GameStore
    /// Text still in the "add" field. The flow adds it when moving on, so nothing typed is lost.
    @Binding var newTask: String

    private var unfinished: [TaskItem] {
        game.todaysTasks.filter { !$0.isDone && $0.habitID == nil }
    }
    private var planned: [TaskItem] {
        game.state.tasks(on: game.tomorrow).filter { $0.habitID == nil }
    }
    private var trimmed: String { newTask.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let unfinished = self.unfinished
        let planned = self.planned
        let habits = game.state.habits

        VStack(alignment: .leading, spacing: 16) {
            Text("Plan tomorrow").font(.title2.bold())

            if !unfinished.isEmpty {
                JournalCard {
                    Text("Still open today").font(.headline)
                    ForEach(unfinished) { task in
                        HStack {
                            Text(task.title).frame(maxWidth: .infinity, alignment: .leading)
                            Button("Carry over") { withAnimation { game.carryOver(task) } }
                                .buttonStyle(.bordered)
                                .fixedSize()
                                .accessibilityLabel(Text("Carry over \(task.title)"))
                        }
                    }
                    Text("Bring along only what still matters. The rest can rest.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            JournalCard {
                Text("Tomorrow so far").font(.headline)
                if planned.isEmpty && habits.isEmpty {
                    Text("Nothing planned yet. One small task is plenty.")
                        .foregroundStyle(.secondary)
                }
                ForEach(habits) { habit in
                    Label {
                        Text(habit.title)
                    } icon: {
                        Image(systemName: "repeat")
                            .foregroundStyle(TaskStyle.accent)
                            .accessibilityLabel(Text("Repeats every day"))
                    }
                }
                ForEach(planned) { task in
                    HStack {
                        Label {
                            Text(task.title)
                        } icon: {
                            Image(systemName: "circle").foregroundStyle(TaskStyle.accent)
                        }
                        Spacer(minLength: 8)
                        Button { withAnimation { game.removeTask(task) } } label: {
                            Image(systemName: "xmark")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .frame(width: 32, height: 32)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Remove \(task.title)"))
                    }
                }
                Divider()
                HStack {
                    TextField("Add a task for tomorrow", text: $newTask)
                        .submitLabel(.done)
                        .onSubmit(add)
                    Button(action: add) { Image(systemName: "plus.circle.fill").font(.title2) }
                        .disabled(trimmed.isEmpty)
                        .accessibilityLabel(Text("Add task"))
                }
                Text("Tasks you plan tonight pay \(Int(Balance.nectar(for: .selfReported, plannedAhead: true))) nectar instead of \(Int(Balance.nectar(for: .selfReported, plannedAhead: false))).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func add() {
        guard !trimmed.isEmpty else { return }
        game.addTask(trimmed, forTomorrow: true)
        newTask = ""
    }
}
