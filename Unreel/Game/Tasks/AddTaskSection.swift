import SwiftUI

/// The field that writes a new task for today, and the way to add a measured one.
struct AddTaskSection: View {
    @EnvironmentObject private var game: GameStore
    @State private var title = ""
    @State private var repeats = false
    /// How the new task is confirmed: nil is a plain tick.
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
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    TextField("New task", text: $title, prompt: Text("New task").foregroundColor(Art.ink.opacity(0.5)))
                        .font(GameUI.font(17, weight: .bold))
                        .foregroundStyle(Art.ink)
                        .tint(GameUI.Palette.header)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit(add)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background {
                            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.75))
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(GameUI.Palette.edge, lineWidth: 2)
                        }
                    Button(action: add) {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .black))
                            .frame(minWidth: 24, minHeight: 26)
                    }
                    .buttonStyle(ChunkyButtonStyle(size: .small))
                    .disabled(trimmed.isEmpty)
                    .accessibilityLabel(Text("Add task"))
                }
                ProofChoice(kind: $proofKind, minutes: $focusMinutes)
                HStack(spacing: 10) {
                    Button { repeats.toggle() } label: {
                        Label("Daily", systemImage: repeats ? "checkmark" : "repeat")
                    }
                    .buttonStyle(ChunkyButtonStyle(color: repeats ? GameUI.Palette.green : GameUI.Palette.gray,
                                                   size: .small, isWide: true))
                    .accessibilityLabel(Text("Repeat every day"))
                    .accessibilityAddTraits(repeats ? .isSelected : [])
                    Button(action: onAddMeasured) {
                        Label("Measured", systemImage: "iphone")
                    }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, size: .small, isWide: true))
                    .accessibilityLabel(Text("Add a measured task"))
                }
            }
            .taskCard()
        }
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
        focused = false
    }
}

/// The tasks the phone can confirm.
struct MeasuredTaskPicker: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss

    private var available: [Measure] {
        Measure.allCases.filter { measure in
            !game.state.habits.contains { $0.measure == measure }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            GameHeader(title: Text("Measured"), onClose: { dismiss() })
            ScrollView {
                if available.isEmpty {
                    Text("All added")
                        .font(GameUI.font(18))
                        .foregroundStyle(.white)
                        .gameOutline()
                        .padding(.top, 32)
                }
                LazyVGrid(columns: GameColumns.two, spacing: 10) {
                    ForEach(available, id: \.self) { measure in
                        Button {
                            add(measure)
                        } label: {
                            row(measure)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(Text(verbatim: TaskText.howConfirmed(measure, targets: game.state.targets)))
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity)
            }
        }
        .background { GameBackdrop() }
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

    /// The number the player has to reach, for the goals that have one.
    private func goalText(_ measure: Measure) -> String? {
        let targets = game.state.targets
        switch measure {
        case .steps: return GameUI.whole(Double(targets.stepGoal))
        case .sleepGoal: return GameTime.short(targets.goalHours * 3600)
        case .bedtimeKept, .lockOn, .workout: return nil
        }
    }

    private func row(_ measure: Measure) -> some View {
        HStack(spacing: 12) {
            Image(systemName: TaskText.symbol(measure))
                .font(.system(size: 22, weight: .heavy))
                .foregroundStyle(GameUI.Palette.header)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: measure.title)
                    .font(GameUI.font(17, weight: .bold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    GameChip { Amount(.nectar, Balance.nectar(for: .measured, plannedAhead: false)) }
                    if let goal = goalText(measure) {
                        GameChip {
                            Image(systemName: "target")
                            Text(verbatim: goal)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "plus")
                .font(.system(size: 18, weight: .black))
                .foregroundStyle(.white)
                .gameOutline()
                .frame(width: 44, height: 40)
                .background { ChunkySlab(color: GameUI.Palette.green, radius: 10, lip: 3) }
                .accessibilityHidden(true)
        }
        .gamePanel(cornerRadius: 16, padding: 12)
        .contentShape(Rectangle())
    }
}
