import SwiftUI

/// The field that writes a new task for today, and the way to add a measured one.
struct AddTaskSection: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.colorScheme) private var scheme
    @State private var title = ""
    @State private var repeats = false
    /// Nil is a plain tick.
    @State private var proofKind: ProofKind?
    @State private var focusMinutes = 25
    @FocusState private var focused: Bool
    private let onAddMeasured: () -> Void

    init(onAddMeasured: @escaping () -> Void) {
        self.onAddMeasured = onAddMeasured
    }

    private var trimmed: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Section {
            HStack {
                TextField("What will you do today?", text: $title)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(add)
                Button(action: add) {
                    Image(systemName: "plus.circle.fill").font(.title2)
                }
                .buttonStyle(.borderless)
                .tint(TaskStyle.accent)
                .disabled(trimmed.isEmpty)
                .accessibilityLabel(Text("Add task"))
            }
            ProofChoice(kind: $proofKind, minutes: $focusMinutes)
            Toggle("Repeat every day", isOn: $repeats)
                .tint(TaskStyle.accent)
            Button(action: onAddMeasured) {
                Label("Add a measured task", systemImage: "iphone")
            }
            .tint(TaskStyle.accent)
        } header: {
            Text("Add a task")
        } footer: {
            Text("You can tick a new task 15 minutes after you write it. Tasks planned the evening before pay more and are ready right away.")
        }
        .listRowBackground(TaskStyle.card(scheme))
    }

    private func add() {
        guard !trimmed.isEmpty else { return }
        switch proofKind {
        case .focus?: game.addProvenTask(trimmed, proof: .focus(minutes: focusMinutes), repeats: repeats)
        case .photo?: game.addProvenTask(trimmed, proof: .photo, repeats: repeats)
        case nil: game.addTask(trimmed, repeats: repeats)
        }
        title = ""
        repeats = false
        proofKind = nil
        focusMinutes = 25
        focused = false
    }
}

/// The tasks the phone can confirm, each with a line on how it does that.
struct MeasuredTaskPicker: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    private var available: [Measure] {
        Measure.allCases.filter { measure in
            !game.state.habits.contains { $0.measure == measure }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if available.isEmpty {
                        Text("You have added every measured task. Your phone is keeping an eye on all of them.")
                    }
                    ForEach(available, id: \.self) { measure in
                        Button {
                            add(measure)
                        } label: {
                            row(measure)
                        }
                        .buttonStyle(.plain)
                    }
                } footer: {
                    Text("Measured tasks repeat every day and pay the most, because your phone confirms them for you.")
                }
                .listRowBackground(TaskStyle.card(scheme))
            }
            .scrollContentBackground(.hidden)
            .background(TaskStyle.background(scheme).ignoresSafeArea())
            .navigationTitle(Text("Measured tasks"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .tint(TaskStyle.accent)
    }

    private func add(_ measure: Measure) {
        game.addTask(measure.title, repeats: true, measure: measure)
        switch measure {
        case .sleepGoal, .steps, .workout:
            // iOS asks only the first time. The sheet closes after the answer,
            // so that the permission screen has something to appear over.
            Task {
                _ = await HealthData.requestAccess()
                dismiss()
                await game.checkMeasuredTasks()
            }
        case .bedtimeKept, .lockOn:
            dismiss()
        }
    }

    private func row(_ measure: Measure) -> some View {
        HStack(spacing: 12) {
            Image(systemName: TaskText.symbol(measure))
                .font(.title3)
                .foregroundStyle(TaskStyle.accent)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(measure.title)
                Text(TaskText.howConfirmed(measure, targets: game.state.targets))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            PayBadge(confirm: .measured, nectar: Balance.nectar(for: .measured, plannedAhead: false))
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
