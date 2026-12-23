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
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var keyboard = KeyboardWatch.shared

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
        VStack(spacing: 0) {
            GameHeader(title: headerTitle, onClose: closeAction)
                .overlay(alignment: .leading) { backButton }
                .overlay(alignment: .trailing) { typingButton }
            ScrollView {
                VStack(spacing: 14) {
                    if let outcome {
                        result(outcome)
                    } else {
                        if !keyboard.isUp { progress }
                        switch step {
                        case .lookBack: lookBack
                        case .plan: JournalPlanStep(newTask: $newTask)
                        case .bed: bed
                        }
                    }
                }
                .padding(14)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                // Above the keyboard there is only room for what is being written.
                if !keyboard.isUp {
                    buttons
                        .frame(maxWidth: 420)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(GameBackdrop())
                }
            }
        }
        .background(GameBackdrop())
        .confirmationDialog(Text("It's still early"), isPresented: $confirmingEarlyBed, titleVisibility: .visible) {
            Button("Go to bed now") { finish(goingToBed: true) }
            Button("Not yet", role: .cancel) {}
        }
        .tint(TaskStyle.accent)
        // A swipe down shouldn't throw away what was written.
        .interactiveDismissDisabled(outcome == nil && hasAnswer)
    }

    // MARK: Header

    private var headerTitle: Text {
        if outcome != nil { return Text("Journal") }
        switch step {
        case .lookBack: return Text("Look back")
        case .plan: return Text("Plan tomorrow")
        case .bed: return Text("Bedtime")
        }
    }

    /// Only the first step can be closed. The later ones go back.
    private var closeAction: (() -> Void)? {
        guard outcome == nil, step == .lookBack, !keyboard.isUp else { return nil }
        return { dismiss() }
    }

    @ViewBuilder private var backButton: some View {
        if outcome == nil, step != .lookBack {
            Button { back() } label: {
                Image(systemName: "chevron.left").font(.system(size: 14, weight: .black))
            }
            .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey, size: .small))
            .padding(.leading, 12)
            .accessibilityLabel(Text("Back"))
        }
    }

    /// Goes on from the header while the keyboard covers the big button.
    @ViewBuilder private var typingButton: some View {
        if keyboard.isUp, outcome == nil, step != .bed {
            Button("Continue") { next() }
                .buttonStyle(ChunkyButtonStyle(size: .small))
                .disabled(!hasAnswer)
                .padding(.trailing, 12)
        }
    }

    // MARK: Steps

    private var progress: some View {
        VStack(spacing: 0) {
            GameProgressBar(share: Double(step.rawValue + 1) / Double(Step.allCases.count))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(step.rawValue + 1) of \(Step.allCases.count)"))
    }

    private var lookBack: some View {
        HStack(alignment: .top, spacing: 14) {
            JournalCard {
                Text("What went well?").font(GameUI.font(18)).accessibilityHidden(true)
                TextField("", text: $wentWell, axis: .vertical)
                    .lineLimit(2...5)
                    .journalField()
                    .accessibilityLabel(Text("What went well?"))
                    .accessibilityHint(Text("Answer one or both. This stays on your phone."))
            }
            JournalCard {
                Text("What got in the way?").font(GameUI.font(18)).accessibilityHidden(true)
                TextField("", text: $gotInTheWay, axis: .vertical)
                    .lineLimit(2...5)
                    .journalField()
                    .accessibilityLabel(Text("What got in the way?"))
            }
        }
    }

    private var bed: some View {
        HStack(spacing: 14) {
            VStack(spacing: 6) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(GameUI.Palette.blue)
                    .accessibilityHidden(true)
                Text(verbatim: JournalDates.time(bedtime))
                    .font(GameUI.font(38))
                    .foregroundStyle(.white)
                    .gameOutline(width: 1.5)
                    .accessibilityLabel(Text("Bedtime is \(JournalDates.time(bedtime))"))
            }
            .frame(maxWidth: .infinity)
            JournalCard { bedFacts }
        }
    }

    @ViewBuilder private var bedFacts: some View {
        Group {
            if inBed {
                GameFactRow(symbol: "zzz", color: GameUI.Palette.blue, title: Text("Asleep"),
                            value: Text(Image(systemName: "checkmark")), spokenValue: Text("Yes"))
            } else {
                GameFactRow(symbol: "clock.fill", color: GameUI.Palette.blue, title: Text("On time"),
                            value: Text(verbatim: "\(JournalDates.time(onTimeFrom)) – \(JournalDates.time(onTimeUntil))"))
                GameFactRow(symbol: "hammer.fill", color: GameUI.Palette.header, title: Text("Night shift"),
                            value: Text(verbatim: NightShiftBadge.multiplier))
                GameFactRow(symbol: "checklist", color: GameUI.Palette.green, title: Text("Tasks"),
                            value: Text(Image(systemName: "pause.fill")), spokenValue: Text("Paused until morning"))
            }
        }
    }

    private func result(_ outcome: Outcome) -> some View {
        VStack(spacing: 14) {
            Image(systemName: outcome.bedOnTime == nil ? "book.closed.fill" : "moon.stars.fill")
                .font(.system(size: 64))
                .foregroundStyle(GameUI.Palette.honey)
                .gameOutline()
                .accessibilityHidden(true)
            (outcome.bedOnTime == nil ? Text("Saved!") : Text("Good night!"))
                .font(GameUI.font(34))
                .foregroundStyle(.white)
                .gameOutline(width: 1.5)
            HStack(spacing: 14) {
                if let trip = outcome.trip {
                    Amount(.nectar, trip.nectar, size: 30)
                        .gamePanel()
                }
                if outcome.bedOnTime == true {
                    NightShiftBadge(size: 28)
                        .gamePanel()
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
    }

    // MARK: Buttons

    @ViewBuilder private var buttons: some View {
        if outcome != nil {
            Button("OK") { dismiss() }.buttonStyle(mainButton)
        } else if step != .bed {
            Button("Continue") { next() }
                .buttonStyle(mainButton)
                .disabled(!hasAnswer)
        } else if inBed {
            Button("Save") { finish(goingToBed: false) }
                .buttonStyle(mainButton)
                .disabled(!hasAnswer)
        } else {
            HStack(spacing: 10) {
                Button("Just save") { finish(goingToBed: false) }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey, size: .large, isWide: true))
                    .accessibilityHint(Text("Saves without going to bed yet"))
                Button("Go to bed") {
                    if Date() < onTimeFrom { confirmingEarlyBed = true } else { finish(goingToBed: true) }
                }
                .buttonStyle(mainButton)
            }
            .disabled(!hasAnswer)
        }
    }

    private var mainButton: ChunkyButtonStyle { ChunkyButtonStyle(size: .large, isWide: true) }

    private func next() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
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
