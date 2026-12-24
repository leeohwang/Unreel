import Combine
import Foundation
import UIKit

/// The intro's own bottom sheets.
enum IntroCard: Equatable { case task, tick, name, sleep }

/// What the player sees of the intro right now, on top of the hive.
enum IntroScene: Equatable {
    case off
    /// Dimmed hive, a character and a bubble.
    case read(IntroLine)
    /// Bright hive. Arrows show what to tap; without arrows there is only something to watch.
    case act(line: IntroLine?, pointers: [IntroPointer], showsHand: Bool)
    case card(IntroCard, IntroLine)
}

/// Runs the guided intro on top of the hive screen.
///
/// It never waits for one particular event. Whenever anything changes (the hive, a
/// sheet, the thing being placed, or a second passing) `evaluate()` looks at how things
/// are and shows what the player needs next. So closing a sheet, cancelling, or
/// quitting the app always ends up at the right arrow, never at a dead end.
@MainActor
final class IntroDirector: ObservableObject {
    static let shared = IntroDirector()

    enum Mode {
        case off
        /// The real intro of a new hive.
        case guided
        /// The intro is over; two last arrows show for a few seconds.
        case farewell
        /// "Replay the intro": only the talking and the raid. Changes nothing in the hive.
        case story
    }

    @Published private(set) var mode: Mode = .off
    @Published private(set) var step: IntroStep = .welcome
    @Published private(set) var scene: IntroScene = .off

    /// Until the last step there is only the hive.
    var hidesTabBar: Bool { mode == .story || (mode == .guided && step != .handover) }

    /// Whether a bubble or card keeps the player from the hive.
    var coversHive: Bool {
        switch scene {
        case .read, .card: return true
        case .off, .act: return false
        }
    }

    private let game = GameStore.shared
    private let guide = HiveGuide.shared
    private let window = IntroWindow()
    private var watching: Set<AnyCancellable> = []

    /// Changes with every step, so that nothing delayed runs in a later one.
    private var run = 0
    private var isEvaluationPlanned = false
    /// Which part of a step the player is in, and for how many seconds (not counting time away from the app).
    private var phase = ""
    private var waited = 0
    private var settledAt: Date?
    private var beat = 0
    /// Whether this step has opened a sheet by itself already. It does that once.
    private var hasOpenedSheet = false
    private var hasStartedRaid = false
    /// Whether the camera has moved to what the bubbles of this step are about.
    private var hasAimed = false
    private var hasShownHand = false
    /// Where the thing being placed was at first.
    private var pickedUpAt: Hex?

    private static let storySteps: [IntroStep] = [.welcome, .taunt, .attack, .raid, .relief]

    private init() {}

    // MARK: Starting and ending

    /// Starts or resumes the intro if this hive hasn't finished it.
    func startIfNeeded() {
        guard !game.state.introDone, mode != .guided else { return }
        begin(.guided)
        go(to: IntroDirector.resumeStep(for: game.state))
    }

    /// Plays the talking and the raid again over the hive as it is.
    func startStory() {
        guard mode == .off, game.state.introDone else { return }
        begin(.story)
        go(to: .welcome)
    }

    private func begin(_ new: Mode) {
        mode = new
        hasShownHand = false
        Shell.shared.tab = .hive
        guide.setRearranging(false)
        guide.cancelPlacement(force: true)
        guide.openSheet = nil
        window.show()

        watching = []
        guide.objectWillChange.sink { [weak self] _ in self?.evaluateSoon() }.store(in: &watching)
        guide.events.sink { [weak self] _ in self?.evaluateSoon() }.store(in: &watching)
        game.$state.sink { [weak self] _ in self?.evaluateSoon() }.store(in: &watching)
        Timer.publish(every: 1, on: .main, in: .common).autoconnect()
            .sink { [weak self] _ in self?.secondPassed() }.store(in: &watching)
    }

    /// The last bubble was read: the hive is the player's. Two arrows stay for a moment.
    private func sayGoodbye() {
        run += 1
        mode = .farewell
        guide.focus(on: queen?.at ?? .zero, zoom: 1)
        guide.allowed = nil
        guide.hidden = []
        guide.finishesForFree = false
        game.introBuildSeconds = GameStore.usualIntroBuildSeconds
        show(.act(line: nil, pointers: [.todayTab, .buildButton], showsHand: false))
        window.watchForTap { [weak self] in self?.end() }
        later(7) { [weak self] in self?.end() }
        Task { await game.finishIntro() }
    }

    private func end() {
        guard mode != .off else { return }
        // The bubbles left it off center.
        if mode == .story { guide.focus(on: queen?.at ?? .zero, zoom: 1) }
        run += 1
        watching = []
        mode = .off
        scene = .off
        guide.allowed = nil
        guide.hidden = []
        guide.finishesForFree = false
        game.introBuildSeconds = GameStore.usualIntroBuildSeconds
        window.hide()
    }

    #if DEBUG
    /// Debug builds only: hold a finger on Hunee.
    func debugSkip() {
        if mode == .guided { sayGoodbye() } else { end() }
    }
    #endif

    // MARK: Steps

    /// Where to go on. The saved number is only a hint: what really exists decides.
    static func resumeStep(for state: GameState) -> IntroStep {
        var step = IntroStep(rawValue: min(max(state.intro?.step ?? 1, 1), IntroStep.handover.rawValue)) ?? .welcome

        if step.rawValue >= IntroStep.alarm.rawValue || state.count(.guardPost) > 0 {
            if state.count(.guardPost) == 0 { return .alarm }
            if state.level(.guardPost) == 0 { return .finishNow }
            if step.rawValue <= IntroStep.finishNow.rawValue { step = .attack }
        }
        // A raid out of nowhere would be odd: Buzzkill announces it again.
        if step == .raid { step = .attack }

        if [.firstTask, .tickTask, .foragers].contains(step) {
            guard let task = firstTask(in: state) else { return .firstTask }
            if !task.isDone { return .tickTask }
            step = state.trips.isEmpty ? .gallery : .foragers
        }
        if step.rawValue > IntroStep.gallery.rawValue, state.level(.ripeningGallery) == 0 { return .gallery }
        if step.rawValue > IntroStep.nursery.rawValue, state.level(.broodNursery) == 0 { return .nursery }
        if step == .nameHive, state.hiveName != nil { step = .upgradeQueen }
        if step.rawValue > IntroStep.upgradeQueen.rawValue, state.level(.queensChamber) < 2 { return .upgradeQueen }
        return step
    }

    static func firstTask(in state: GameState) -> TaskItem? {
        state.tasks.first { $0.measure == nil && $0.habitID == nil }
    }
    var firstTask: TaskItem? { IntroDirector.firstTask(in: game.state) }

    private func go(to new: IntroStep) {
        run += 1
        phase = ""
        waited = 0
        settledAt = nil
        beat = 0
        hasOpenedSheet = false
        hasStartedRaid = false
        hasAimed = false
        step = new
        save()
        switch new {
        case .foragers: guide.focus(on: Balance.gate, zoom: 1.3)
        case .alarm, .gallery, .nursery: guide.focus(on: queen?.at ?? .zero, zoom: 1)
        // A little lower, so that the arrow over her clears the line at the top.
        case .upgradeQueen: guide.focus(on: (queen?.at ?? .zero) + Hex(1, -2), zoom: 1)
        default: break
        }
        evaluate()
    }

    /// Building the Guard Post is several numbered steps but one task, so moving
    /// between them only changes the number.
    private func note(_ new: IntroStep) {
        guard step != new else { return }
        step = new
        save()
    }

    private func save() {
        if mode == .guided, game.introStep != step.rawValue { game.setIntroStep(step.rawValue) }
    }

    private func goOn() {
        if mode == .story {
            if let i = IntroDirector.storySteps.firstIndex(of: step), i + 1 < IntroDirector.storySteps.count {
                go(to: IntroDirector.storySteps[i + 1])
            } else {
                end()
            }
        } else if let next = step.next {
            go(to: next)
        } else {
            sayGoodbye()
        }
    }

    // MARK: Looking at how things are

    private func evaluateSoon() {
        guard !isEvaluationPlanned else { return }
        isEvaluationPlanned = true
        // What was announced has happened by then.
        Task { @MainActor [weak self] in
            self?.isEvaluationPlanned = false
            self?.evaluate()
        }
    }

    private func secondPassed() {
        guard UIApplication.shared.applicationState == .active, !Shell.shared.showInstagram else { return }
        waited += 1
        window.show()
        evaluate()
    }

    private func evaluate() {
        guard mode == .guided || mode == .story else { return }
        if Shell.shared.tab != .hive { Shell.shared.tab = .hive }
        hidePieces()

        switch step {
        case .welcome, .taunt, .attack, .relief, .handover: read()
        case .alarm, .guardPost, .placeGuard, .finishNow: build(.guardPost)
        case .raid: raid()
        case .firstTask:
            if firstTask == nil { show(card: .task, IntroScript.taskLine) } else { goOn() }
        case .tickTask: tickTask()
        case .foragers: foragers()
        case .gallery: build(.ripeningGallery)
        case .nursery: build(.broodNursery)
        case .nameHive: show(card: .name, IntroScript.nameLine)
        case .upgradeQueen: upgradeQueen()
        case .sleep: show(card: .sleep, IntroScript.sleepLine)
        }
    }

    private func hidePieces() {
        var hidden = Set(HiveHUDPiece.allCases)
        if mode == .guided {
            if step.rawValue >= IntroStep.alarm.rawValue { hidden.remove(.buildButton) }
            if step.rawValue >= IntroStep.foragers.rawValue { hidden.remove(.resources) }
            if step == .handover { hidden = [] }
        }
        if guide.hidden != hidden { guide.hidden = hidden }
    }

    private func allow(_ controls: Set<HiveControl>, finishesForFree: Bool = false) {
        if guide.allowed != controls { guide.allowed = controls }
        if guide.finishesForFree != finishesForFree { guide.finishesForFree = finishesForFree }
    }

    private func closeSheet() {
        if guide.openSheet != nil { guide.openSheet = nil }
    }

    /// Seconds in one part of a step count from its beginning.
    private func enter(_ name: String) {
        guard phase != name else { return }
        phase = name
        waited = 0
    }

    private func show(_ new: IntroScene) {
        guard scene != new else { return }
        scene = new
        guard UIAccessibility.isVoiceOverRunning, case .act(let line, let pointers, _) = new else { return }
        // The arrows and lines are only drawn, so they are said aloud.
        let words = [line?.text].compactMap { $0 } + pointers.map { IntroScript.instruction($0) }
        if !words.isEmpty { UIAccessibility.post(notification: .announcement, argument: words.joined(separator: " ")) }
    }

    private func show(card: IntroCard, _ line: IntroLine) {
        closeSheet()
        allow([])
        show(.card(card, line))
    }

    private func act(_ line: IntroLine?, _ pointers: [IntroPointer] = [], showsHand: Bool = false) {
        show(.act(line: line, pointers: pointers, showsHand: showsHand))
    }

    private func later(_ seconds: Double, _ body: @escaping @MainActor () -> Void) {
        let now = run
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard let self, self.run == now else { return }
            body()
        }
    }

    /// A short breath at the end of a step, so the player sees what happened. True once it is over.
    private func hasSettled(_ seconds: Double) -> Bool {
        if let settledAt { return Date() >= settledAt }
        settledAt = Date().addingTimeInterval(seconds)
        later(seconds + 0.05) { [weak self] in self?.evaluate() }
        return false
    }

    // MARK: Reading

    private func read() {
        closeSheet()
        allow([])
        aim()
        let lines = IntroScript.read(step)
        if beat < lines.count { show(.read(lines[beat])) } else { goOn() }
    }

    /// Brings what the bubble is about into view, a little above the middle.
    private func aim() {
        guard !hasAimed, guide.hasDrawn else { return }
        hasAimed = true
        let subject: StructureKind
        switch step {
        case .gallery: subject = .ripeningGallery
        case .nursery: subject = .broodNursery
        default: subject = .queensChamber
        }
        let at = game.state.structures.first { $0.kind == subject }?.at ?? .zero
        // Straight down, so that it ends up higher on the screen, above the bubble.
        guide.focus(on: at + Hex(-1, 2), zoom: 1)
    }

    /// The player has read the bubble.
    func continueReading() {
        guard case .read = scene else { return }
        beat += 1
        evaluate()
    }

    // MARK: Building

    private var queen: Structure? { game.state.structures.first { $0.kind == .queensChamber } }

    private func topUp(for cost: Double) {
        if game.state.honey < cost { game.introTopUp(honey: cost) }
    }

    /// Build button, build list, placing, waiting: one chamber from start to end.
    private func build(_ kind: StructureKind) {
        let isGuard = kind == .guardPost

        if let structure = game.state.structures.first(where: { $0.kind == kind }) {
            guard structure.level >= 1 else {
                if isGuard { hurry(structure) } else { watchBuilders(structure) }
                return
            }
            closeSheet()
            allow([])
            if settledAt == nil { act(nil) }
            guard hasSettled(1.2) else { return }
            if isGuard { go(to: .attack) } else { read() }
            return
        }

        if let placement = guide.placement {
            guard placement.kind == kind, placement.moving == nil else {
                guide.cancelPlacement(force: true)
                return
            }
            enter("placing")
            if isGuard { note(.placeGuard) }
            // Whoever has dragged it needn't be shown how.
            if let pickedUpAt, pickedUpAt != placement.at { hasShownHand = true }
            pickedUpAt = pickedUpAt ?? placement.at
            allow([.confirmPlacement])
            if !placement.fits {
                act(IntroScript.doesNotFit)
            } else {
                act(isGuard ? IntroScript.placeGuardPost : nil, [.confirm], showsHand: isGuard && !hasShownHand)
            }
            return
        }
        pickedUpAt = nil
        if phase == "placing", isGuard { hasShownHand = true }

        topUp(for: Balance.cost(kind, toLevel: 1).honey)
        // The first one takes longer, so there is something to hurry up.
        game.introBuildSeconds = isGuard ? 25 : GameStore.usualIntroBuildSeconds

        if guide.isBuildListOpen {
            enter("list")
            if isGuard { note(.guardPost) }
            allow([.buildItem(kind)])
            act(isGuard ? IntroScript.pickGuardPost : nil, [.buildRow(kind)])
            // The row may be hard to find with very large text.
            if waited >= 45 {
                waited = 0
                guide.startPlacing(kind)
            }
            return
        }

        enter("button")
        closeSheet()
        if isGuard { note(.alarm) }
        allow([.buildButton])
        let line: IntroLine? = isGuard ? IntroScript.tapBuild
            : (kind == .broodNursery ? IntroScript.buildNursery : IntroScript.buildGallery)
        act(line, [.buildButton])
    }

    /// The Guard Post is being built: its sheet opens and offers to finish it for nothing.
    private func hurry(_ structure: Structure) {
        let id = structure.id
        hasShownHand = true
        note(.finishNow)
        if guide.selected == id {
            enter("finish")
            allow([.finishNow(id)], finishesForFree: true)
            act(IntroScript.finishGuardPost, [.finishNow(id)])
        } else if !hasOpenedSheet {
            hasOpenedSheet = true
            enter("opening")
            allow([], finishesForFree: true)
            act(nil)
            openSheet(of: id)
        } else if phase != "opening" || waited >= 2 {
            enter("closed")
            allow([.structure(id), .finishNow(id)], finishesForFree: true)
            act(IntroScript.openGuardPost, [.structure(id, structure.kind)])
            if UIAccessibility.isVoiceOverRunning, waited >= 3 { openSheet(of: id) }
        }
        finishIfStuck(structure)
    }

    private func watchBuilders(_ structure: Structure) {
        enter("building")
        closeSheet()
        allow([])
        act(nil)
        finishIfStuck(structure)
    }

    /// The hive finishes builds by itself. This is only for the unexpected.
    private func finishIfStuck(_ structure: Structure) {
        guard waited >= 40, let build = game.state.build(for: structure.id) else { return }
        waited = 0
        game.finishNow(build, free: true)
    }

    /// Lets the world catch up first, so the camera can bring the structure into view.
    private func openSheet(of id: UUID) {
        later(0.6) { [weak self] in
            guard let self, self.guide.openSheet == nil, self.guide.placement == nil,
                  self.game.state.structure(id) != nil else { return }
            self.guide.openSheet = .structure(id)
        }
    }

    private func upgradeQueen() {
        guard let queen else {
            goOn()
            return
        }
        if queen.level >= 2 {
            closeSheet()
            allow([])
            if settledAt == nil { act(nil) }
            if hasSettled(1.2) { read() }
            return
        }
        if game.state.build(for: queen.id) != nil {
            watchBuilders(queen)
            return
        }
        if game.state.level(.ripeningGallery) == 0 {
            go(to: .gallery)
            return
        }
        if game.state.level(.broodNursery) == 0 {
            go(to: .nursery)
            return
        }
        topUp(for: Balance.cost(.queensChamber, toLevel: 2).honey)
        game.introBuildSeconds = GameStore.usualIntroBuildSeconds

        if guide.selected == queen.id {
            enter("upgrade")
            allow([.upgrade(queen.id)])
            act(IntroScript.tapUpgrade, [.upgrade(queen.id)])
            if waited >= 60 {
                waited = 0
                game.upgrade(queen)
            }
        } else {
            enter("chamber")
            closeSheet()
            allow([.structure(queen.id)])
            act(IntroScript.upgradeQueen, [.structure(queen.id, queen.kind)])
            // VoiceOver can't tap things in the world.
            if UIAccessibility.isVoiceOverRunning, waited >= 4 {
                waited = 0
                openSheet(of: queen.id)
            }
        }
    }

    // MARK: Watching

    private func raid() {
        allow([])
        act(nil)
        if !hasStartedRaid {
            hasStartedRaid = true
            // The fight is drawn above her chamber, so the camera aims a little higher.
            guide.focus(on: (queen?.at ?? .zero) + Hex(1, -2), zoom: 1)
            let now = run
            later(0.7) { [weak self] in
                self?.guide.playRaid(wasps: 3) { [weak self] in
                    // Also called for a raid this step has given up on.
                    guard let self, self.run == now else { return }
                    self.goOn()
                }
            }
        }
        if waited >= 25 { goOn() }
    }

    private func foragers() {
        closeSheet()
        allow([])
        if !game.state.trips.isEmpty, waited < 15 {
            act(IntroScript.foragersOut)
        } else {
            act(IntroScript.foragersHome)
            // They still have to fly in and carry it to the cells.
            if hasSettled(6) { goOn() }
        }
    }

    // MARK: Cards

    static let shortestTask = 2

    static func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    func addTask(_ title: String) {
        let title = IntroDirector.trimmed(title)
        guard step == .firstTask, firstTask == nil, title.count >= IntroDirector.shortestTask else { return }
        game.addTask(title)
        evaluate()
    }

    private func tickTask() {
        guard let task = firstTask else {
            go(to: .firstTask)
            return
        }
        if !task.isDone { show(card: .tick, IntroScript.tickLine) } else if hasSettled(0.8) { goOn() }
    }

    func tick() {
        guard step == .tickTask, let task = firstTask, !task.isDone else { return }
        game.introTick(task)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        evaluate()
    }

    func nameHive(_ name: String) {
        guard step == .nameHive else { return }
        let name = IntroDirector.trimmed(name)
        game.setHiveName(name.isEmpty ? IntroScript.nameSuggestion : name)
        goOn()
    }

    func sleepIsSet() {
        guard step == .sleep else { return }
        goOn()
    }
}
