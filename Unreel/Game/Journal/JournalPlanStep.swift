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

        HStack(alignment: .top, spacing: 14) {
            if !unfinished.isEmpty {
                JournalCard {
                    Text("Still open").font(GameUI.font(18))
                    ForEach(unfinished) { task in
                        HStack(spacing: 8) {
                            Text(verbatim: task.title)
                                .font(GameUI.font(16, weight: .bold))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button("Carry over") { withAnimation { game.carryOver(task) } }
                                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, size: .small))
                                .fixedSize()
                                .accessibilityLabel(Text("Carry over \(task.title)"))
                        }
                    }
                }
            }

            JournalCard {
                // The header says it already, unless there are two cards.
                if !unfinished.isEmpty { Text("Tomorrow").font(GameUI.font(18)) }
                ForEach(habits) { habit in
                    HStack(spacing: 10) {
                        symbol("repeat").accessibilityLabel(Text("Repeats every day"))
                        Text(verbatim: habit.title).font(GameUI.font(16, weight: .bold))
                        Spacer(minLength: 8)
                        Amount(.nectar, Balance.nectar(for: habit.confirm, plannedAhead: true)).fixedSize()
                    }
                }
                ForEach(planned) { task in
                    HStack(spacing: 10) {
                        symbol("circle").accessibilityHidden(true)
                        Text(verbatim: task.title).font(GameUI.font(16, weight: .bold))
                        Spacer(minLength: 8)
                        Amount(.nectar, Balance.nectar(for: task.confirm, plannedAhead: task.plannedAhead)).fixedSize()
                        Button { withAnimation { game.removeTask(task) } } label: {
                            Image(systemName: "xmark").font(.system(size: 12, weight: .black))
                        }
                        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.red, size: .small))
                        .accessibilityLabel(Text("Remove \(task.title)"))
                    }
                }
                HStack(spacing: 8) {
                    TextField("Add a task", text: $newTask)
                        .submitLabel(.done)
                        .onSubmit(add)
                        .journalField()
                    Amount(.nectar, Balance.nectar(for: .selfReported, plannedAhead: true)).fixedSize()
                    Button(action: add) {
                        Image(systemName: "plus").font(.system(size: 16, weight: .black))
                    }
                    .buttonStyle(ChunkyButtonStyle(size: .small))
                    .disabled(trimmed.isEmpty)
                    .accessibilityLabel(Text("Add task"))
                }
            }
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 18, weight: .heavy))
            .foregroundStyle(GameUI.Palette.header)
            .frame(width: 26)
    }

    private func add() {
        guard !trimmed.isEmpty else { return }
        game.addTask(trimmed, forTomorrow: true)
        newTask = ""
    }
}
