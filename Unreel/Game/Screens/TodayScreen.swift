import SwiftUI
import UIKit

/// The checklist: today's tasks, the foragers they sent out, and new tasks.
///
/// The shell refreshes the game every second, which redraws this screen and
/// keeps its countdowns moving.
struct TodayScreen: View {
    @EnvironmentObject var game: GameStore

    @State private var notice: Notice?
    @State private var habitToRemove: TaskItem?
    @State private var askingAboutHabit = false
    @State private var pickingMeasured = false
    @State private var focusTask: TaskItem?
    @State private var photoTask: TaskItem?

    private struct Notice: Equatable {
        let id = UUID()
        var result: GameState.TickResult?
        /// For a proven task that has to wait.
        var block: GameState.ProofBlock?
    }

    private var fullPayLeft: Int {
        let done = game.todaysTasks.filter { $0.isDone && $0.confirm == .selfReported }.count
        return max(0, Balance.selfReportedFullPayPerDay - done)
    }

    var body: some View {
        let now = Date()
        let tasks = game.todaysTasks
        let open = tasks.filter { !$0.isDone }
        let done = tasks.filter { $0.isDone }

        VStack(spacing: 0) {
            topStrip(now: now)
            // Tasks on the left, new ones and the foragers out on the right.
            HStack(spacing: 0) {
                // A list only for its swipe to delete; its own look is switched off.
                List {
                    Section {
                        if tasks.isEmpty { emptyState }
                        ForEach(open) { task in
                            openRow(task, now: now)
                                .taskCard()
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button { remove(task) } label: { Label("Delete", systemImage: "trash") }
                                        .tint(.red)
                                }
                                .swipeActions(edge: .leading, allowsFullSwipe: false) { skipButton(task) }
                        }
                        ForEach(game.skippedToday) { habit in
                            SkippedRow(habit: habit) { withAnimation { game.unskipHabit(habit) } }
                                .taskCard()
                        }
                        ForEach(done) { task in
                            TaskRow(task: task, block: .alreadyDone, fullPay: true, now: now) {}
                                .taskCard()
                        }
                    }
                }
                .taskList()
                .safeAreaInset(edge: .bottom) { noticeBar }

                List {
                    AddTaskSection { pickingMeasured = true }

                    if !game.state.trips.isEmpty {
                        Section {
                            Text("Foraging")
                                .font(GameUI.font(18))
                                .foregroundStyle(.white)
                                .gameOutline()
                                .accessibilityAddTraits(.isHeader)
                                .taskListRow()
                            ForEach(game.state.trips) { trip in
                                TripRow(trip: trip, now: now).taskCard()
                            }
                        }
                    }
                }
                .taskList()
            }
        }
        .background { GameBackdrop() }
        .gameConfirm(isPresented: $askingAboutHabit, title: Text("Delete daily task?"), confirm: Text("Stop repeating"),
                     confirmColor: GameUI.Palette.red, cancel: Text("Keep")) {
            guard let task = habitToRemove else { return }
            endFocus(of: task)
            game.removeTask(task, stopRepeating: true)
        }
        // The tabs stay in reach beside the panel: leaving the screen means no.
        .onDisappear { askingAboutHabit = false }
        .sheet(isPresented: $pickingMeasured) {
            MeasuredTaskPicker().environmentObject(game)
        }
        .fullScreenCover(item: $focusTask) { task in
            FocusScreen(task: task).environmentObject(game)
        }
        .fullScreenCover(item: $photoTask) { task in
            PhotoProofSheet(task: task) { photoDone($0) }.environmentObject(game)
        }
        .task(id: notice?.id) {
            guard notice != nil else { return }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            if !Task.isCancelled { withAnimation { notice = nil } }
        }
    }

    // MARK: Parts

    /// The title and the streak on the left, the nectar on the right.
    private func topStrip(now: Date) -> some View {
        HStack(spacing: 8) {
            Text("Today")
                .font(GameUI.font(26))
                .foregroundStyle(.white)
                .gameOutline()
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            GameChip {
                Image(systemName: "flame.fill").foregroundStyle(streakIsSafe ? Color.orange : GameUI.Palette.gray)
                Text(verbatim: "\(game.state.streak.count)")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Streak: \(game.state.streak.count) days"))
            .accessibilityHint(streakIsSafe ? Text("Today is already counted.") : Text("One tick or a journal entry keeps it going."))
            if game.state.isAsleep(at: now) {
                GameChip { Image(systemName: "moon.stars.fill") }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("The hive is asleep. Ticks count again in the morning."))
            }
            NectarFlowChip()
            Spacer(minLength: 0)
            ResourceBar(resource: .nectar, value: game.state.nectar, cap: game.state.nectarCap, width: 116)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .gameStrip()
    }

    /// The flame is lit once today counts.
    private var streakIsSafe: Bool { game.state.streak.lastActionDay == game.today }

    private var emptyState: some View {
        HStack(spacing: 10) {
            BeeIcon(size: 34)
            Text("No tasks yet").font(GameUI.font(17, weight: .bold))
        }
        .taskCard()
    }

    @ViewBuilder private var noticeBar: some View {
        if let notice {
            GameChip {
                if let result = notice.result { noticeContent(result) }
                if let block = notice.block { blockContent(block) }
            }
            // Over the list it would otherwise be squeezed, and the amount cut to dots.
            .fixedSize()
            .padding(.bottom, 10)
            .contentShape(Rectangle())
            .onTapGesture { withAnimation { self.notice = nil } }
            .accessibilityElement(children: .combine)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    /// Two words on why a proven task has to wait.
    @ViewBuilder private func blockContent(_ block: GameState.ProofBlock) -> some View {
        Image(systemName: block == .hiveAsleep ? "moon.fill" : "clock.fill")
        if let reason = ProofText.reason(block) {
            Text(verbatim: reason).font(GameUI.font(18))
        }
        if let wait = ProofText.wait(block, now: Date()) {
            Text(verbatim: wait).font(GameUI.font(18)).monospacedDigit()
        }
    }

    @ViewBuilder private func openRow(_ task: TaskItem, now: Date) -> some View {
        if let plan = game.state.proof(of: task) {
            ProofTaskRow(task: task, plan: plan, block: game.proofBlock(task), now: now) { prove(task, plan) }
        } else {
            TaskRow(task: task, block: game.state.tickBlock(task, now: now),
                    fullPay: fullPayLeft > 0, now: now) { tick(task) }
        }
    }

    /// Only for daily tasks, and not while their focus timer runs.
    @ViewBuilder private func skipButton(_ task: TaskItem) -> some View {
        if task.habitID != nil, game.state.focus?.taskID != task.id {
            Button {
                withAnimation { _ = game.skipHabit(task) }
            } label: {
                Label("Skip today", systemImage: "forward.end.fill")
            }
            .tint(GameUI.Palette.blue)
        }
    }

    /// The nectar on its way and when it lands, or two words on why the tap did nothing.
    @ViewBuilder private func noticeContent(_ result: GameState.TickResult) -> some View {
        if case .sent(let trip) = result {
            BeeIcon(size: 24)
            Amount(.nectar, trip.nectar, size: 20)
            Image(systemName: "clock.fill").padding(.leading, 8)
            Text(verbatim: GameTime.short(trip.returnsAt.timeIntervalSinceNow))
                .font(GameUI.font(18))
                .monospacedDigit()
        } else {
            Image(systemName: result == .hiveAsleep ? "moon.fill" : "clock.fill")
            if let reason = TaskText.reason(result) {
                Text(verbatim: reason).font(GameUI.font(18))
            }
            if let wait = TaskText.wait(result, now: Date()) {
                Text(verbatim: wait).font(GameUI.font(18)).monospacedDigit()
            }
        }
    }

    // MARK: Actions

    private func tick(_ task: TaskItem) {
        let result = game.tick(task)
        if case .sent = result {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        let text = TaskText.explanation(result, now: Date())
        withAnimation { notice = Notice(result: result) }
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    /// Opens a proven task's focus timer or camera, or says why it has to wait.
    private func prove(_ task: TaskItem, _ plan: ProofPlan) {
        // A session whose task is gone would keep every other timer from starting.
        if game.state.focus != nil, game.focusTask == nil { game.cancelFocus() }
        if game.state.focus?.taskID == task.id {
            focusTask = task
        } else if let block = game.proofBlock(task) {
            withAnimation { notice = Notice(block: block) }
        } else if plan.kind == .focus {
            focusTask = task
        } else {
            photoTask = task
        }
    }

    private func photoDone(_ result: GameState.PhotoResult?) {
        photoTask = nil
        switch result {
        case .sent(let trip)?:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation { notice = Notice(result: .sent(trip)) }
        case .blocked(let block)?:
            withAnimation { notice = Notice(block: block) }
        case nil:
            break
        }
    }

    /// Stops the focus timer of a task that is about to be deleted.
    private func endFocus(of task: TaskItem) {
        if game.state.focus?.taskID == task.id { game.cancelFocus() }
    }

    private func remove(_ task: TaskItem) {
        if task.habitID != nil {
            habitToRemove = task
            askingAboutHabit = true
        } else {
            endFocus(of: task)
            withAnimation { game.removeTask(task) }
        }
    }
}

private extension View {
    /// A plain list without the system's look.
    func taskList() -> some View {
        self
            .listStyle(.plain)
            .contentMargins(.top, 7, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
    }
}
