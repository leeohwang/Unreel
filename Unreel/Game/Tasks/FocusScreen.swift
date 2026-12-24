import SwiftUI
import UIKit

/// The focus timer: starts a session for a task, counts it down, and collects its pay.
struct FocusScreen: View {
    @EnvironmentObject private var game: GameStore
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
        .background { GameBackdrop() }
        // An alert, because a dialog in landscape shows no way to say no.
        .alert(Text("Give up this session?"), isPresented: $givingUp) {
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
                Text(verbatim: task.title)
                    .font(GameUI.font(22))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
                controls(phase)
            }
            .frame(maxWidth: 320)
        }
        .gamePanel(cornerRadius: 22, padding: 20)
        .environment(\.colorScheme, .light)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func dial(_ phase: Phase, now: Date) -> some View {
        ZStack {
            Circle()
                .stroke(GameUI.Palette.track, lineWidth: 14)
            Circle()
                .trim(from: 0, to: filled(phase, now: now))
                .stroke(GameUI.Palette.honey, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
            dialFace(phase, now: now)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(28)
        }
        .padding(7)
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 280, maxHeight: 280)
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
                Text(verbatim: "\(minutes)").font(GameUI.font(72))
                Text("min").font(GameUI.font(18))
            }
            .accessibilityElement(children: .combine)
        case .running(let session):
            Text(TaskText.clock(until: session.endsAt, now: now))
                .font(GameUI.font(60))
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
            Amount(.nectar, Double(nectar), size: 44)
        }
    }

    @ViewBuilder private func controls(_ phase: Phase) -> some View {
        switch phase {
        case .ready:
            modeLabel(locked: FocusLock.canLock)
            if let problem {
                Text(verbatim: problem).font(GameUI.font(15, weight: .bold))
            }
            HStack(spacing: 10) {
                Button("Cancel") { dismiss() }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.gray, isWide: true))
                Button("Start", action: start)
                    .buttonStyle(ChunkyButtonStyle(isWide: true))
            }
        case .running(let session):
            modeLabel(locked: session.locked)
            HStack(spacing: 10) {
                Button("Give up") { givingUp = true }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.red, size: .small, isWide: true))
                if session.locked {
                    // The lock holds without Nectar on screen, so the session goes on.
                    Button("Hide") { dismiss() }
                        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.gray, size: .small, isWide: true))
                }
            }
        case .finished:
            Button("Collect", action: collect)
                .buttonStyle(ChunkyButtonStyle(size: .large, isWide: true))
        case .lost(let locked):
            lostReason(locked: locked)
                .font(GameUI.font(16, weight: .bold))
                .multilineTextAlignment(.center)
            Button("OK") { clearLost(locked: locked) }
                .buttonStyle(ChunkyButtonStyle(isWide: true))
        case .collected:
            Button("OK") { dismiss() }
                .buttonStyle(ChunkyButtonStyle(isWide: true))
        }
    }

    private func modeLabel(locked: Bool) -> some View {
        GameChip {
            Image(systemName: locked ? "lock.fill" : "iphone")
            locked ? Text("Apps locked") : Text("Keep Nectar open")
        }
    }

    private func lostReason(locked: Bool) -> Text {
        locked ? Text("The lock was turned off") : Text("Nectar was closed for too long")
    }

    // MARK: Actions

    private func start() {
        if let block = game.startFocus(task) {
            problem = ProofText.reason(block) ?? String(localized: "Not now")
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
