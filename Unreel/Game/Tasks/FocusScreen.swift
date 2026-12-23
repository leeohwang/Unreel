import SwiftUI
import UIKit

/// The focus timer: starts a session for a task, counts it down, and collects its pay.
struct FocusScreen: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    let task: TaskItem

    /// How the session ended, kept here because the store forgets it once it is collected.
    @State private var outcome: Outcome?
    /// Why the timer couldn't start.
    @State private var problem: String?
    @State private var givingUp = false

    private enum Outcome: Equatable {
        case collected(nectar: Int)
        case lost(locked: Bool)
    }

    private enum Phase: Equatable {
        case ready
        case running(FocusSession)
        case finished
        case lost(locked: Bool)
        case collected(nectar: Int)
    }

    /// This task's session, if it is the one running.
    private var session: FocusSession? {
        guard let session = game.state.focus, session.taskID == task.id else { return nil }
        return session
    }

    private var phase: Phase {
        switch outcome {
        case .collected(let nectar)?: return .collected(nectar: nectar)
        case .lost(let locked)?: return .lost(locked: locked)
        case nil: break
        }
        guard let session else { return .ready }
        switch game.focusStatus {
        case .none: return .ready
        case .running: return .running(session)
        case .finished: return .finished
        case .broken: return .lost(locked: session.locked)
        }
    }

    private var minutes: Int {
        max(Balance.focusMinMinutes, game.state.proof(of: task)?.focusMinutes ?? 25)
    }

    /// Without the lock Nectar has to stay on screen, so the phone must not fall asleep.
    private var keepsAwake: Bool {
        if case .running(let session) = phase { return !session.locked }
        return false
    }

    /// Side by side in landscape, stacked in portrait.
    private var layout: AnyLayout {
        verticalSizeClass == .compact ? AnyLayout(HStackLayout(spacing: 40)) : AnyLayout(VStackLayout(spacing: 28))
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            content(phase, now: Date())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskStyle.background(scheme).ignoresSafeArea())
        .confirmationDialog(Text("Give up this session?"), isPresented: $givingUp, titleVisibility: .visible) {
            Button("Give up", role: .destructive, action: giveUp)
            Button("Keep going", role: .cancel) {}
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = keepsAwake }
        .onChange(of: keepsAwake) { _, awake in UIApplication.shared.isIdleTimerDisabled = awake }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    // MARK: Parts

    private func content(_ phase: Phase, now: Date) -> some View {
        layout {
            dial(phase, now: now)
            VStack(spacing: 16) {
                Text(task.title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(TaskStyle.text(scheme))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                controls(phase)
            }
            .frame(maxWidth: 360)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func dial(_ phase: Phase, now: Date) -> some View {
        ZStack {
            Circle()
                .stroke(TaskStyle.accent.opacity(0.2), lineWidth: 14)
            Circle()
                .trim(from: 0, to: filled(phase, now: now))
                .stroke(TaskStyle.accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
            dialFace(phase, now: now)
                .foregroundStyle(TaskStyle.text(scheme))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(28)
        }
        .padding(7)
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 320, maxHeight: 320)
    }

    /// How much of the ring is filled: the share of the time that is left.
    private func filled(_ phase: Phase, now: Date) -> CGFloat {
        switch phase {
        case .ready, .finished, .collected: return 1
        case .lost: return 0
        case .running(let session):
            let total = max(1, session.endsAt.timeIntervalSince(session.startedAt))
            return CGFloat(max(0, min(1, session.endsAt.timeIntervalSince(now) / total)))
        }
    }

    @ViewBuilder private func dialFace(_ phase: Phase, now: Date) -> some View {
        switch phase {
        case .ready:
            VStack(spacing: 0) {
                Text("\(minutes)").font(.system(size: 80, weight: .bold, design: .rounded))
                Text("min").font(.title3.weight(.semibold))
            }
            .accessibilityElement(children: .combine)
        case .running(let session):
            Text(TaskText.clock(until: session.endsAt, now: now))
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .accessibilityLabel(Text("Time left"))
                .accessibilityValue(Text(TaskText.clock(until: session.endsAt, now: now)))
        case .finished:
            Image(systemName: "checkmark")
                .font(.system(size: 80, weight: .bold))
                .accessibilityLabel(Text("Time is up"))
        case .lost:
            Image(systemName: "xmark")
                .font(.system(size: 80, weight: .bold))
                .accessibilityHidden(true)
        case .collected(let nectar):
            HStack(spacing: 8) {
                Text("+\(nectar)")
                    .font(.system(size: 64, weight: .bold, design: .rounded))
                    .monospacedDigit()
                ResourceIcon(resource: .nectar, size: 48)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Paid \(nectar) nectar"))
        }
    }

    @ViewBuilder private func controls(_ phase: Phase) -> some View {
        switch phase {
        case .ready:
            modeLabel(locked: FocusLock.canLock)
            if let problem {
                Text(problem)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button("Start", action: start)
                .buttonStyle(HoneyButtonStyle())
            Button("Cancel") { dismiss() }
                .foregroundStyle(TaskStyle.text(scheme))
        case .running(let session):
            modeLabel(locked: session.locked)
            if session.locked {
                // The lock holds without Nectar on screen, so the session goes on.
                Button("Hide") { dismiss() }
                    .buttonStyle(HoneyButtonStyle())
            }
            Button("Give up") { givingUp = true }
                .font(.subheadline)
                .foregroundStyle(.secondary)
        case .finished:
            Button("Collect", action: collect)
                .buttonStyle(HoneyButtonStyle())
        case .lost(let locked):
            Text("Session lost")
                .font(.headline)
                .foregroundStyle(TaskStyle.text(scheme))
            lostReason(locked: locked)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Done") { clearLost(locked: locked) }
                .buttonStyle(HoneyButtonStyle())
        case .collected:
            Button("Done") { dismiss() }
                .buttonStyle(HoneyButtonStyle())
        }
    }

    private func modeLabel(locked: Bool) -> some View {
        Label {
            locked ? Text("Your locked apps stay locked") : Text("Keep Nectar open")
        } icon: {
            Image(systemName: locked ? "lock.fill" : "iphone").foregroundStyle(TaskStyle.accent)
        }
        .font(.subheadline)
        .foregroundStyle(TaskStyle.text(scheme))
    }

    private func lostReason(locked: Bool) -> Text {
        locked ? Text("The lock was turned off") : Text("Nectar was closed for too long")
    }

    // MARK: Actions

    private func start() {
        if let block = game.startFocus(task) {
            let text = ProofText.explanation(block, now: Date())
            problem = text.isEmpty ? String(localized: "This task can't be started now.") : text
        } else {
            problem = nil
        }
    }

    private func collect() {
        let locked = session?.locked ?? false
        switch game.finishFocus() {
        case .sent(let trip):
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            outcome = .collected(nectar: Int(trip.nectar))
        case .broken:
            outcome = .lost(locked: locked)
        case .notYet:
            break
        case .none:
            dismiss()
        }
    }

    /// Clears a lost session, so the task can be started again.
    private func clearLost(locked: Bool) {
        outcome = .lost(locked: locked)
        if session != nil { game.finishFocus() }
        dismiss()
    }

    private func giveUp() {
        // The time may have run out while the question was showing.
        guard case .running = game.focusStatus else { return }
        game.cancelFocus()
        dismiss()
    }
}
