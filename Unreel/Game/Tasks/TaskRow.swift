import SwiftUI

/// One of today's tasks: its title, its pay and a check button. Only the check
/// is a button, so scrolling never ticks by accident.
struct TaskRow: View {
    let task: TaskItem
    /// Why it can't be ticked right now, or nil when it can.
    let block: GameState.TickResult?
    /// Self-reported tasks pay only a little after the day's full-pay ticks.
    let fullPay: Bool
    let now: Date
    let onTick: () -> Void

    private var pay: Double {
        if task.isDone { return task.nectarPaid }
        if task.confirm == .selfReported && !fullPay { return Balance.selfReportedOverLimitNectar }
        return Balance.nectar(for: task.confirm, plannedAhead: task.plannedAhead)
    }

    private var status: String? {
        guard let block else { return nil }
        return TaskText.status(block, now: now)
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: task.title)
                    .font(GameUI.font(17, weight: .bold))
                    .strikethrough(task.isDone)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    GameChip { Amount(.nectar, pay) }
                    if task.confirm == .proven {
                        mark(task.proof.map { ProofText.symbol($0.kind) } ?? "book.closed.fill").accessibilityHidden(true)
                    }
                    if task.habitID != nil {
                        mark("repeat").accessibilityLabel(Text("Repeats every day"))
                    }
                }
            }
            Spacer(minLength: 0)
            control
        }
        .opacity(task.isDone ? 0.65 : 1)
    }

    private func mark(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .heavy))
            .foregroundStyle(GameUI.Palette.header)
    }

    @ViewBuilder private var control: some View {
        if task.isDone {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 30, weight: .heavy))
                .foregroundStyle(GameUI.Palette.green)
                .frame(width: 44, height: 44)
                .accessibilityLabel(Text("Done"))
        } else if task.confirm == .measured {
            // Nothing to press: the phone ticks this one.
            Image(systemName: task.measure.map { TaskText.symbol($0) } ?? "iphone")
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(GameUI.Palette.header)
                .frame(width: 44, height: 44)
                .accessibilityLabel(Text("Your phone confirms this one"))
        } else {
            // Still tappable while it has to wait: the tap then says why.
            Button(action: onTick) {
                checkLabel.frame(minWidth: 32, minHeight: 26)
            }
            .buttonStyle(ChunkyButtonStyle(color: block == nil ? GameUI.Palette.green : GameUI.Palette.gray, size: .small))
            .fixedSize()
            .accessibilityLabel(Text("Tick \(task.title)"))
            .accessibilityValue(Text(verbatim: status ?? ""))
        }
    }

    @ViewBuilder private var checkLabel: some View {
        if let block {
            if let wait = TaskText.wait(block, now: now) {
                Text(verbatim: wait).monospacedDigit()
            } else {
                Image(systemName: block == .hiveAsleep ? "moon.fill" : "clock.fill")
            }
        } else {
            Image(systemName: "checkmark").font(.system(size: 18, weight: .black))
        }
    }
}

/// Foragers on their way home with a finished task's nectar.
struct TripRow: View {
    let trip: ForagerTrip
    let now: Date

    private var share: Double {
        let length = trip.returnsAt.timeIntervalSince(trip.leftAt)
        guard length > 0 else { return 1 }
        return now.timeIntervalSince(trip.leftAt) / length
    }

    var body: some View {
        HStack(spacing: 12) {
            BeeIcon(size: 34)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(verbatim: trip.scout)
                        .font(GameUI.font(16, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    GameChip { Amount(.nectar, trip.nectar) }
                    GameChip {
                        Image(systemName: "clock.fill")
                        Text(verbatim: TaskText.clock(until: trip.returnsAt, now: now)).monospacedDigit()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Back in \(TaskText.minutes(until: trip.returnsAt, now: now)) min"))
                }
                GameProgressBar(share: share, color: GameUI.Palette.honey, height: 12)
            }
        }
    }
}
