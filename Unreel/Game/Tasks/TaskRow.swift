import SwiftUI

/// "2x" and the nectar a task pays.
struct PayBadge: View {
    let confirm: Confirmation
    let nectar: Double

    private var multiple: Int {
        switch confirm {
        case .selfReported: return 1
        case .proven: return 2
        case .measured: return 3
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Text("\(multiple)x").fontWeight(.bold)
            ResourceIcon(resource: .nectar, size: 13)
            Text("\(Int(nectar))").monospacedDigit()
        }
        .font(.caption)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(TaskStyle.accent.opacity(0.18), in: Capsule())
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Pays \(Int(nectar)) nectar"))
    }
}

/// One of today's tasks. Only the circle is a button, so scrolling never ticks by accident.
struct TaskRow: View {
    let task: TaskItem
    /// Why it can't be ticked right now, or nil when it can.
    let block: GameState.TickResult?
    /// Self-reported tasks pay only a little after the day's full-pay ticks.
    let fullPay: Bool
    let now: Date
    let onTick: () -> Void

    private var pay: Double {
        if task.confirm == .selfReported && !fullPay { return Balance.selfReportedOverLimitNectar }
        return Balance.nectar(for: task.confirm, plannedAhead: task.plannedAhead)
    }

    private var status: String? {
        guard let block else { return nil }
        return TaskText.status(block, now: now)
    }

    var body: some View {
        HStack(spacing: 12) {
            leading
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(task.title)
                        .strikethrough(task.isDone)
                        .foregroundStyle(task.isDone ? .secondary : .primary)
                    if task.habitID != nil {
                        Image(systemName: "repeat")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(Text("Repeats every day"))
                    }
                }
                if !task.isDone, let status {
                    Text(status)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if task.isDone {
                HStack(spacing: 4) {
                    Text("+\(Int(task.nectarPaid))").monospacedDigit()
                    ResourceIcon(resource: .nectar, size: 14)
                }
                .font(.subheadline.weight(.semibold))
                .fixedSize()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Paid \(Int(task.nectarPaid)) nectar"))
            } else {
                PayBadge(confirm: task.confirm, nectar: pay)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private var leading: some View {
        if task.isDone {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(TaskStyle.accent)
                .frame(width: 36, height: 36)
                .accessibilityLabel(Text("Done"))
        } else if task.confirm == .measured {
            Image(systemName: task.measure.map { TaskText.symbol($0) } ?? "iphone")
                .font(.title3)
                .foregroundStyle(TaskStyle.accent)
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)
        } else {
            // Still tappable while it has to wait: the tap then explains why.
            Button(action: onTick) {
                Image(systemName: block == nil ? "circle" : "circle.dotted")
                    .font(.title2)
                    .foregroundStyle(block == nil ? TaskStyle.accent : Color.secondary)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Tick \(task.title)"))
            .accessibilityValue(Text(status ?? ""))
        }
    }
}

/// Foragers on their way home with a finished task's nectar.
struct TripRow: View {
    let trip: ForagerTrip
    let now: Date

    var body: some View {
        HStack(spacing: 12) {
            ResourceIcon(resource: .nectar, size: 22)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(trip.scout) found \(Int(trip.nectar)) nectar")
                Text(trip.taskTitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(TaskText.clock(until: trip.returnsAt, now: now))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .fixedSize()
                .accessibilityLabel(Text("Back in \(TaskText.minutes(until: trip.returnsAt, now: now)) min"))
        }
        .padding(.vertical, 4)
    }
}
