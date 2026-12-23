import SwiftUI
import UIKit

/// The evening journal: look back, plan tomorrow, put the hive to bed.
struct JournalFlow: View {
    enum Step: Int, CaseIterable { case lookBack, plan, bed }

    /// What happened at the end, shown before the sheet closes.
    private struct Outcome {
        var trip: ForagerTrip?
        /// Nil when the entry was saved without going to bed.
        var bedOnTime: Bool?
    }

    @EnvironmentObject private var game: GameStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    @State private var step: Step
    @State private var wentWell: String
    @State private var gotInTheWay: String
    @State private var newTask = ""
    @State private var outcome: Outcome?
    @State private var confirmingEarlyBed = false

    init(entry: JournalEntry?, startAt: Step = .lookBack) {
        _step = State(initialValue: startAt)
        _wentWell = State(initialValue: entry?.wentWell ?? "")
        _gotInTheWay = State(initialValue: entry?.gotInTheWay ?? "")
    }

    private func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var hasAnswer: Bool { !trim(wentWell).isEmpty || !trim(gotInTheWay).isEmpty }
    private var inBed: Bool { game.state.inBedSince != nil }
    private var bedtime: Date { game.state.bedtime(forDayOf: Date()) }
    private var onTimeFrom: Date { bedtime.addingTimeInterval(-Balance.bedEarlyWindow) }
    private var onTimeUntil: Date { bedtime.addingTimeInterval(Balance.bedLateWindow) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let outcome {
                        result(outcome)
                    } else {
                        progress
                        switch step {
                        case .lookBack: lookBack
                        case .plan: JournalPlanStep(newTask: $newTask)
                        case .bed: bed
                        }
                    }
                }
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .background(TaskStyle.background(scheme).ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                buttons
                    .padding()
                    .background(TaskStyle.background(scheme).ignoresSafeArea())
            }
            .navigationTitle(Text("Evening journal"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if outcome == nil {
                        if step == .lookBack {
                            Button("Cancel") { dismiss() }
                        } else {
                            Button("Back") { back() }
                        }
                    }
                }
            }
            .confirmationDialog(Text("It is still early."), isPresented: $confirmingEarlyBed, titleVisibility: .visible) {
                Button("Put the hive to bed now") { finish(goingToBed: true) }
                Button("Not yet", role: .cancel) {}
            } message: {
                Text("The night shift starts if you go to bed from \(JournalDates.time(onTimeFrom)). Once the hive is asleep, ticks wait until the morning.")
            }
        }
        .tint(TaskStyle.accent)
        // A swipe down shouldn't throw away what was written.
        .interactiveDismissDisabled(outcome == nil && hasAnswer)
    }

    // MARK: Steps

    private var progress: some View {
        HStack(spacing: 8) {
            ForEach(Step.allCases, id: \.self) { s in
                Capsule()
                    .fill(TaskStyle.accent.opacity(s.rawValue <= step.rawValue ? 1 : 0.25))
                    .frame(height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(step.rawValue + 1) of \(Step.allCases.count)"))
    }

    private var lookBack: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Look back").font(.title2.bold())
            JournalCard {
                Text("What went well today?").font(.headline)
                TextField("One line is enough", text: $wentWell, axis: .vertical)
                    .lineLimit(1...4)
                    .accessibilityLabel(Text("What went well today?"))
            }
            JournalCard {
                Text("What got in the way?").font(.headline)
                TextField("One line is enough", text: $gotInTheWay, axis: .vertical)
                    .lineLimit(1...4)
                    .accessibilityLabel(Text("What got in the way?"))
            }
            Text("Answer one or both. This is just for you, and it stays on your phone.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var bed: some View {
        let wake = GameState.next(minutes: game.state.targets.wakeMinutes, after: bedtime)
        return VStack(alignment: .leading, spacing: 16) {
            Text("Put the hive to bed").font(.title2.bold())
            JournalCard {
                Label {
                    Text("Bedtime is \(JournalDates.time(bedtime))").font(.headline)
                } icon: {
                    Image(systemName: "moon.stars.fill").foregroundStyle(TaskStyle.accent)
                }
                if inBed {
                    Text("The hive is already asleep. You can still save your journal.")
                } else {
                    Text("Go to bed between \(JournalDates.time(onTimeFrom)) and \(JournalDates.time(onTimeUntil)), and the night shift starts: your builders work at double speed until \(JournalDates.time(wake)).")
                    Text("While the hive sleeps, ticks wait until the morning.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func result(_ outcome: Outcome) -> some View {
        VStack(spacing: 16) {
            Image(systemName: outcome.bedOnTime == nil ? "book.closed.fill" : "moon.stars.fill")
                .font(.system(size: 52))
                .foregroundStyle(TaskStyle.accent)
                .accessibilityHidden(true)
            if let onTime = outcome.bedOnTime {
                Text("Good night, hive").font(.title2.bold())
                if onTime {
                    Text("The night shift has started. Builders work at double speed until morning.")
                } else {
                    Text("The hive is asleep and everyone is cozy. Tomorrow is a new chance for a night shift.")
                }
            } else {
                Text("Your journal is saved").font(.title2.bold())
                if !inBed { Text("You can put the hive to bed whenever you are ready.") }
            }
            if let trip = outcome.trip {
                JournalCard {
                    Label {
                        Text("\(trip.scout) is bringing home \(Int(trip.nectar)) nectar for your journal.")
                    } icon: {
                        ResourceIcon(resource: .nectar)
                    }
                }
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    // MARK: Buttons

    @ViewBuilder private var buttons: some View {
        if outcome != nil {
            Button("Done") { dismiss() }.buttonStyle(HoneyButtonStyle())
        } else if step != .bed {
            Button("Continue") { next() }
                .buttonStyle(HoneyButtonStyle())
                .disabled(!hasAnswer)
        } else if inBed {
            Button("Save journal") { finish(goingToBed: false) }
                .buttonStyle(HoneyButtonStyle())
                .disabled(!hasAnswer)
        } else {
            VStack(spacing: 12) {
                Button("Put the hive to bed") {
                    if Date() < onTimeFrom { confirmingEarlyBed = true } else { finish(goingToBed: true) }
                }
                .buttonStyle(HoneyButtonStyle())
                Button("Save without going to bed yet") { finish(goingToBed: false) }
                    .font(.subheadline)
            }
            .disabled(!hasAnswer)
        }
    }

    private func next() {
        if step == .plan {
            let title = trim(newTask)
            if !title.isEmpty { game.addTask(title, forTomorrow: true) }
            newTask = ""
        }
        if let after = Step(rawValue: step.rawValue + 1) { withAnimation { step = after } }
    }

    private func back() {
        if let before = Step(rawValue: step.rawValue - 1) { withAnimation { step = before } }
    }

    private func finish(goingToBed: Bool) {
        guard outcome == nil else { return }
        let trip = game.sealJournal(wentWell: trim(wentWell), gotInTheWay: trim(gotInTheWay))
        let onTime: Bool? = goingToBed ? game.putToBed() : nil
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation { outcome = Outcome(trip: trip, bedOnTime: onTime) }
    }
}
