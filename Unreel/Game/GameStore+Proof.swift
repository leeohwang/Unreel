import UIKit

/// The store's side of proven tasks, habit skips and the Journal Comb collection.
/// The rules are in Core/Proof.swift.
extension GameStore {

    // MARK: Proven tasks

    @discardableResult
    func addProvenTask(_ title: String, proof: ProofPlan, forTomorrow: Bool = false, repeats: Bool = false) -> TaskItem {
        act { $0.addProvenTask(title: title, proof: proof, forTomorrow: forTomorrow, repeats: repeats, now: $1) }
    }

    /// Why a proven task can't be started or handed in right now, or nil.
    func proofBlock(_ task: TaskItem) -> GameState.ProofBlock? { state.proofBlock(task, now: Date()) }

    // MARK: Focus timer

    /// The task the running focus timer belongs to.
    var focusTask: TaskItem? { state.focus.flatMap { s in state.tasks.first { $0.id == s.taskID } } }

    var focusStatus: GameState.FocusStatus {
        state.focusStatus(now: Date(), lockHeld: state.focus?.locked == true ? FocusLock.isOn : true)
    }

    /// Starts the timer. The user's locked apps are held shut for its length when the
    /// lock is set up; otherwise the session needs Nectar to stay on screen.
    @discardableResult
    func startFocus(_ task: TaskItem) -> GameState.ProofBlock? {
        if let block = state.proofBlock(task, now: Date()) { return block }
        if state.focus != nil { return .focusRunning }
        let locked = FocusLock.begin()
        let block = act { $0.startFocus(task.id, locked: locked, now: $1) }
        if block != nil {
            FocusLock.end()
        } else if let session = state.focus {
            FocusLock.scheduleDoneAlert(at: session.endsAt, title: task.title)
        }
        return block
    }

    /// Collects a finished session (or clears a broken one).
    @discardableResult
    func finishFocus() -> GameState.FocusResult {
        let held = state.focus?.locked == true ? FocusLock.isOn : true
        let result = act { $0.finishFocus(now: $1, lockHeld: held) }
        if case .notYet = result { return result }
        FocusLock.end()
        FocusLock.cancelDoneAlert()
        return result
    }

    func cancelFocus() {
        act { s, _ in s.cancelFocus() }
        FocusLock.end()
        FocusLock.cancelDoneAlert()
    }

    /// Tells a running session that Nectar left the screen or came back.
    func focusScene(active: Bool) {
        guard state.focus != nil else { return }
        act { s, now in
            if active { s.focusCameBack(now: now) } else { s.focusLeftApp(now: now) }
        }
    }

    // MARK: Photo proof

    /// Hands in a photo just taken with the camera.
    @discardableResult
    func provePhoto(_ task: TaskItem, image: UIImage) -> GameState.PhotoResult {
        if let block = state.proofBlock(task, now: Date()) { return .blocked(block) }
        guard let file = ProofPhotos.save(image, for: task.id) else { return .blocked(.wrongKind) }
        return act { $0.provePhoto(task.id, file: file, now: $1) }
    }

    // MARK: Skipping a habit

    @discardableResult
    func skipHabit(_ task: TaskItem) -> Bool { act { $0.skipHabit(taskID: task.id, now: $1) } }

    func unskipHabit(_ habit: Habit) { act { $0.unskipHabit(habit.id, now: $1) } }

    var skippedToday: [Habit] { state.skippedHabits(on: today) }

    // MARK: Journal Comb

    func markCombFramesSeen() {
        guard state.combFrames.contains(where: { !$0.seen }) else { return }
        act { s, _ in s.markCombFramesSeen() }
    }
}
