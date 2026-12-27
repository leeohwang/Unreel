import Combine
import SwiftUI
import UIKit

/// Shows each day's lesson of the first week: a few bubbles from Hunee over the dimmed
/// hive, then a bouncing arrow at the new thing. The rules are in Core/FirstWeek.swift.
///
/// Like the intro, it never depends on one event. `showIfDue()` may be called at any
/// time and only starts a lesson when one is waiting and nothing else is going on.
@MainActor
final class FirstWeekDirector: ObservableObject {
    static let shared = FirstWeekDirector()

    /// The bubble being read, if any. While it is set the hive is dimmed.
    @Published private(set) var line: IntroLine?
    /// The new thing an arrow points at after the reading.
    @Published private(set) var pointing: FirstWeekFeature?

    var isReading: Bool { line != nil }

    private let game = GameStore.shared
    private var queue: [IntroLine] = []
    private var day: FirstWeekDay?
    /// A lesson shown again from the card changes nothing in the hive.
    private var isReplay = false
    private var run = 0

    private init() {}

    /// Starts the lesson that is waiting, if the hive is free for it. Called about once a
    /// second while the game shows, so a lesson that had to wait starts as soon as it can.
    func showIfDue() {
        let state = game.state
        let guide = HiveGuide.shared
        guard !isReading, IntroDirector.shared.mode == .off, let day = state.firstWeekLesson,
              // Hunee says one thing at a time.
              HuneeTips.shared.showing == nil,
              // A raid that just landed, a goal just met and the morning report go first.
              state.raidToShow == nil, !(state.week?.goal.map { $0.isMet && !$0.metSeen } ?? false),
              game.report == nil, !state.morningReportDue(now: Date()),
              Shell.shared.tab == .hive, !Shell.shared.showInstagram,
              UIApplication.shared.applicationState == .active,
              guide.placement == nil, guide.openSheet == nil, !guide.isRearranging,
              !isSheetUp else { return }
        start(day, replay: false)
    }

    /// Whether any sheet covers the game (some screens keep their sheets to themselves).
    private var isSheetUp: Bool {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        return windows.contains { $0.windowLevel == .normal && $0.rootViewController?.presentedViewController != nil }
    }

    /// Shows a day's bubbles again, from the first week's card.
    func replay(_ day: FirstWeekDay) {
        guard !isReading, IntroDirector.shared.mode == .off else { return }
        start(day, replay: true)
    }

    private func start(_ day: FirstWeekDay, replay: Bool) {
        var lines = FirstWeekScript.lines(for: day, state: game.state)
        guard !lines.isEmpty else { return }
        run += 1
        self.day = day
        isReplay = replay
        pointing = nil
        Shell.shared.tab = .hive
        line = lines.removeFirst()
        queue = lines
    }

    /// A tap on the bubble: the next one, or the end of the reading.
    func continueReading() {
        guard isReading else { return }
        if queue.isEmpty { finishReading() } else { line = queue.removeFirst() }
    }

    private func finishReading() {
        line = nil
        guard let day else { return }
        if !isReplay {
            game.act { state, now in
                state.markFirstWeekSeen(day, now: now)
                // On the dance day and the scout day she lands a few seconds later.
                state.sendFirstWeekErrand(day, now: now)
            }
        }
        // Hunee has just said what the new section is for.
        if let section = day.unlocks?.explains { HuneeTips.shared.remember(section) }
        point(at: day.unlocks)
    }

    private func point(at feature: FirstWeekFeature?) {
        pointing = feature
        guard feature != nil else { return }
        run += 1
        let mine = run
        // The arrow leaves by itself if the player looks elsewhere.
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 25_000_000_000)
            guard let self, self.run == mine else { return }
            self.pointing = nil
        }
    }

    /// The player tapped the thing the arrow points at.
    func used(_ feature: FirstWeekFeature) {
        guard pointing == feature else { return }
        HiveGuide.shared.restArrow()
        pointing = nil
    }
}

extension GameStore {
    #if DEBUG
    /// Debug builds only: starts the first week, or opens its next day now.
    func debugFirstWeek() { act { $0.debugFirstWeek(now: $1) } }
    #endif
}
