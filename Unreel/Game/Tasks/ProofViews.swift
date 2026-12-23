import SwiftUI

/// The words shown when a proven task can't be started or handed in.
enum ProofText {
    /// The full explanation after a tap, or "" when there is nothing useful to say.
    static func explanation(_ block: GameState.ProofBlock, now: Date) -> String {
        switch block {
        case .tooNew(let until):
            return String(localized: "A photo can be handed in 15 minutes after writing the task. \(TaskText.ready(at: until, now: now)).")
        case .hiveAsleep:
            return String(localized: "The hive is asleep. It counts again in the morning.")
        case .focusRunning:
            return String(localized: "Another focus timer is running.")
        case .alreadyDone, .notToday, .wrongKind:
            return ""
        }
    }

    /// The short state of the running focus timer: its clock, or what comes next.
    static func focus(_ status: GameState.FocusStatus, now: Date) -> String {
        switch status {
        case .running(let until): return TaskText.clock(until: until, now: now)
        case .finished: return String(localized: "Collect")
        case .broken: return String(localized: "Session lost")
        case .none: return ""
        }
    }
}

/// How a new task will be confirmed, and for a focus timer, how long it runs.
/// Makes one list row, or two when Focus is chosen.
struct ProofChoice: View {
    /// Nil is a plain tick.
    @Binding var kind: ProofKind?
    @Binding var minutes: Int

    var body: some View {
        Picker("Confirmed by", selection: $kind) {
            Label("Tick 1x", systemImage: "checkmark.circle").tag(ProofKind?.none)
            Label("Focus 2x", systemImage: "timer").tag(ProofKind?.some(.focus))
            Label("Photo 2x", systemImage: "camera.fill").tag(ProofKind?.some(.photo))
        }
        .pickerStyle(.segmented)
        .labelsHidden()

        if kind == .focus {
            Picker("Focus time", selection: $minutes) {
                ForEach(Balance.focusMinuteChoices, id: \.self) { choice in
                    Text("\(choice) min").tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }
}

/// One of today's open proven tasks. The icon starts its focus timer or opens the camera.
struct ProofTaskRow: View {
    @EnvironmentObject private var game: GameStore

    let task: TaskItem
    let plan: ProofPlan
    /// Why it can't be started right now, or nil when it can.
    let block: GameState.ProofBlock?
    let now: Date
    let onStart: () -> Void

    /// Whether the running focus timer is this task's.
    private var hasSession: Bool { game.state.focus?.taskID == task.id }

    private var waiting: Bool { block != nil && !hasSession }

    private var status: String? {
        if hasSession { return ProofText.focus(game.focusStatus, now: now) }
        if let block {
            switch block {
            case .tooNew(let until): return TaskText.ready(at: until, now: now)
            case .hiveAsleep: return String(localized: "Counts again in the morning")
            case .focusRunning, .alreadyDone, .notToday, .wrongKind: return nil
            }
        }
        guard plan.kind == .focus else { return nil }
        return String(localized: "\(plan.focusMinutes ?? 25) min")
    }

    var body: some View {
        HStack(spacing: 12) {
            // Still tappable while it has to wait: the tap then explains why.
            Button(action: onStart) {
                Image(systemName: plan.kind == .focus ? "timer" : "camera.fill")
                    .font(.title3)
                    .foregroundStyle(waiting ? Color.secondary : TaskStyle.accent)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(plan.kind == .focus ? Text("Focus on \(task.title)") : Text("Take a photo for \(task.title)"))
            .accessibilityValue(Text(status ?? ""))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(task.title)
                    if task.habitID != nil {
                        Image(systemName: "repeat")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(Text("Repeats every day"))
                    }
                }
                if let status {
                    Text(status)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            PayBadge(confirm: .proven, nectar: Balance.nectar(for: .proven, plannedAhead: false))
        }
        .padding(.vertical, 4)
    }
}

/// The focus timer that is running, at the top of today's tasks.
struct FocusBar: View {
    let task: TaskItem
    let status: GameState.FocusStatus
    let now: Date
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                Image(systemName: "timer")
                    .frame(width: 36)
                    .accessibilityHidden(true)
                Text("Focus: \(task.title)")
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(ProofText.focus(status, now: now))
                    .monospacedDigit()
                    .fixedSize()
            }
            .font(.headline)
            .foregroundStyle(TaskStyle.accent)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }
}
