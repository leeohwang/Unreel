import SwiftUI

/// The words for a proven task that can't be started or handed in.
enum ProofText {
    /// Two words on why, shown after a tap.
    static func reason(_ block: GameState.ProofBlock) -> String? {
        switch block {
        case .tooNew: return String(localized: "New task")
        case .hiveAsleep: return String(localized: "Hive asleep")
        case .focusRunning: return String(localized: "Timer running")
        case .alreadyDone: return String(localized: "Already done")
        case .notToday: return String(localized: "Another day")
        case .wrongKind: return nil
        }
    }

    /// The wait, such as "12m", when it is a matter of minutes.
    static func wait(_ block: GameState.ProofBlock, now: Date) -> String? {
        if case .tooNew(let until) = block { return GameTime.short(max(1, until.timeIntervalSince(now))) }
        return nil
    }

    static func symbol(_ kind: ProofKind) -> String { kind == .focus ? "timer" : "camera.fill" }
}

/// How a new task will be confirmed, and for a focus timer, how long it runs.
struct ProofChoice: View {
    /// Nil is a plain tick.
    @Binding var kind: ProofKind?
    @Binding var minutes: Int

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                choice(nil, Text("Tick"), "checkmark", pay: Balance.nectar(for: .selfReported, plannedAhead: false))
                choice(.focus, Text("Focus"), ProofText.symbol(.focus), pay: Balance.nectar(for: .proven, plannedAhead: false))
                choice(.photo, Text("Photo"), ProofText.symbol(.photo), pay: Balance.nectar(for: .proven, plannedAhead: false))
            }
            if kind == .focus {
                HStack(spacing: 8) {
                    ForEach(Balance.focusMinuteChoices, id: \.self) { m in
                        Button { minutes = m } label: { Text(verbatim: "\(m)m") }
                            .buttonStyle(ChunkyButtonStyle(color: minutes == m ? GameUI.Palette.green : GameUI.Palette.gray,
                                                           size: .small, isWide: true))
                            .accessibilityLabel(Text("\(m) minutes"))
                            .accessibilityAddTraits(minutes == m ? .isSelected : [])
                    }
                }
            }
        }
    }

    private func choice(_ value: ProofKind?, _ title: Text, _ symbol: String, pay: Double) -> some View {
        Button { kind = value } label: {
            // Two lines: in landscape the three buttons share half the screen.
            VStack(spacing: 2) {
                HStack(spacing: 5) {
                    Image(systemName: symbol)
                    title
                }
                Amount(.nectar, pay, size: 13)
            }
        }
        .buttonStyle(ChunkyButtonStyle(color: kind == value ? GameUI.Palette.green : GameUI.Palette.gray,
                                       size: .small, isWide: true))
        .accessibilityAddTraits(kind == value ? .isSelected : [])
    }
}

/// One of today's open proven tasks. Its button starts the focus timer or opens the camera.
struct ProofTaskRow: View {
    @EnvironmentObject private var game: GameStore

    let task: TaskItem
    let plan: ProofPlan
    /// Why it can't be started right now, or nil when it can.
    let block: GameState.ProofBlock?
    let now: Date
    let onStart: () -> Void

    /// The running focus timer, if it is this task's.
    private var session: FocusSession? {
        guard let s = game.state.focus, s.taskID == task.id else { return nil }
        return s
    }

    private var waiting: Bool { block != nil && session == nil }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: task.title)
                    .font(GameUI.font(17, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    GameChip { Amount(.nectar, Balance.nectar(for: .proven, plannedAhead: false)) }
                    if plan.kind == .focus {
                        GameChip {
                            Image(systemName: "timer")
                            Text(verbatim: GameTime.short(Double(plan.focusMinutes ?? 25) * 60))
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("\(plan.focusMinutes ?? 25) minutes"))
                    }
                    if task.habitID != nil {
                        Image(systemName: "repeat")
                            .font(.system(size: 14, weight: .heavy))
                            .foregroundStyle(GameUI.Palette.header)
                            .accessibilityLabel(Text("Repeats every day"))
                    }
                }
            }
            Spacer(minLength: 0)
            // Still tappable while it has to wait: the tap then says why.
            Button(action: onStart) {
                label.frame(minWidth: 32, minHeight: 26)
            }
            .buttonStyle(ChunkyButtonStyle(color: waiting ? GameUI.Palette.gray : (session == nil ? GameUI.Palette.blue : GameUI.Palette.honey),
                                           size: .small))
            .fixedSize()
            .accessibilityLabel(plan.kind == .focus ? Text("Focus on \(task.title)") : Text("Take a photo for \(task.title)"))
        }
    }

    @ViewBuilder private var label: some View {
        if session != nil {
            switch game.focusStatus {
            case .running(let until): Text(verbatim: TaskText.clock(until: until, now: now)).monospacedDigit()
            case .finished: Image(systemName: "checkmark").font(.system(size: 18, weight: .black))
            case .broken, .none: Image(systemName: "xmark").font(.system(size: 18, weight: .black))
            }
        } else if let block, let wait = ProofText.wait(block, now: now) {
            Text(verbatim: wait).monospacedDigit()
        } else if block == .hiveAsleep {
            Image(systemName: "moon.fill")
        } else {
            Image(systemName: ProofText.symbol(plan.kind)).font(.system(size: 16, weight: .black))
        }
    }
}

/// A habit skipped for today, with the way to bring it back.
struct SkippedRow: View {
    let habit: Habit
    let onBringBack: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "forward.end.fill")
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(GameUI.Palette.header)
                .accessibilityLabel(Text("Skipped today"))
            Text(verbatim: habit.title)
                .font(GameUI.font(17, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(action: onBringBack) {
                Image(systemName: "arrow.uturn.backward").font(.system(size: 16, weight: .black))
                    .frame(minWidth: 32, minHeight: 26)
            }
            .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.gray, size: .small))
            .fixedSize()
            .accessibilityLabel(Text("Bring back \(habit.title)"))
        }
        .opacity(0.8)
    }
}
