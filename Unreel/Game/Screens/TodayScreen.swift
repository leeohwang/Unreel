import SwiftUI
import UIKit

/// The checklist: today's tasks, the foragers they sent out, and new tasks.
///
/// The shell refreshes the game every second, which redraws this screen and
/// keeps its countdowns moving.
struct TodayScreen: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.colorScheme) private var scheme

    @State private var notice: Notice?
    @State private var habitToRemove: TaskItem?
    @State private var askingAboutHabit = false
    @State private var pickingMeasured = false

    private struct Notice: Equatable {
        let id = UUID()
        let text: String
        let sent: Bool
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

        NavigationStack {
            List {
                header(now: now)

                Section {
                    if tasks.isEmpty { emptyState }
                    ForEach(open) { task in
                        TaskRow(task: task, block: game.state.tickBlock(task, now: now),
                                fullPay: fullPayLeft > 0, now: now) { tick(task) }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button { remove(task) } label: { Label("Delete", systemImage: "trash") }
                                    .tint(.red)
                            }
                    }
                    ForEach(done) { task in
                        TaskRow(task: task, block: .alreadyDone, fullPay: true, now: now) {}
                    }
                } header: {
                    Text("Today's tasks")
                } footer: {
                    if !tasks.isEmpty { Text("Your bees add a little extra nectar to every trip.") }
                }
                .listRowBackground(TaskStyle.card(scheme))

                if !game.state.trips.isEmpty {
                    Section {
                        ForEach(game.state.trips) { trip in TripRow(trip: trip, now: now) }
                    } header: {
                        Text("Out foraging")
                    }
                    .listRowBackground(TaskStyle.card(scheme))
                }

                AddTaskSection { pickingMeasured = true }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(TaskStyle.background(scheme).ignoresSafeArea())
            .navigationTitle(Text("Today"))
            .safeAreaInset(edge: .bottom) { noticeBar }
            .confirmationDialog(Text("This task repeats every day."), isPresented: $askingAboutHabit,
                                titleVisibility: .visible, presenting: habitToRemove) { task in
                Button("Stop repeating and delete", role: .destructive) {
                    game.removeTask(task, stopRepeating: true)
                }
                Button("Keep it", role: .cancel) {}
            } message: { _ in
                Text("If today is not the day for it, you can simply leave it open. Would you like to stop repeating it?")
            }
            .sheet(isPresented: $pickingMeasured) {
                MeasuredTaskPicker().environmentObject(game)
            }
        }
        .task(id: notice?.id) {
            guard notice != nil else { return }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            if !Task.isCancelled { withAnimation { notice = nil } }
        }
    }

    // MARK: Parts

    private func header(now: Date) -> some View {
        // Before 4 am it is still the evening before in the hive.
        let gameDate = now.addingTimeInterval(-Double(Balance.dayStartHour) * 3600)
        let streak = game.state.streak
        return Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(gameDate, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(TaskStyle.text(scheme))
                Label {
                    streakText(streak)
                } icon: {
                    Image(systemName: "flame.fill").foregroundStyle(TaskStyle.accent)
                }
                Label {
                    fullPayText
                } icon: {
                    Image(systemName: "checkmark.circle").foregroundStyle(TaskStyle.accent)
                }
                if game.state.isAsleep(at: now) {
                    Label {
                        Text("The hive is asleep. Ticks count again in the morning.")
                    } icon: {
                        Image(systemName: "moon.stars.fill").foregroundStyle(TaskStyle.accent)
                    }
                }
            }
            .font(.subheadline)
            .padding(.vertical, 4)
        }
        .listRowBackground(TaskStyle.card(scheme))
    }

    private func streakText(_ streak: Streak) -> Text {
        if streak.count == 0 { return Text("One tick or a journal entry starts your streak.") }
        if streak.lastActionDay == game.today { return Text("Streak: \(streak.count). Today is already counted.") }
        return Text("Streak: \(streak.count). One tick or a journal entry keeps it going.")
    }

    private var fullPayText: Text {
        switch fullPayLeft {
        case 0: return Text("All full-pay ticks are used for today. More ticks still bring a little nectar.")
        case 1: return Text("1 full-pay tick left today.")
        default: return Text("\(fullPayLeft) full-pay ticks left today.")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            ResourceIcon(resource: .honey, size: 40)
                .accessibilityHidden(true)
            Text("The foragers are ready to fly.")
                .font(.headline)
            Text("Add one small thing you want to do today. When you tick it off, they go out for nectar.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    @ViewBuilder private var noticeBar: some View {
        if let notice {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: notice.sent ? "paperplane.fill" : "info.circle.fill")
                    .foregroundStyle(TaskStyle.accent)
                    .accessibilityHidden(true)
                Text(notice.text)
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal)
            .padding(.bottom, 8)
            .onTapGesture { withAnimation { self.notice = nil } }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: Actions

    private func tick(_ task: TaskItem) {
        let result = game.tick(task)
        var sent = false
        if case .sent = result {
            sent = true
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        let text = TaskText.explanation(result, now: Date())
        withAnimation { notice = Notice(text: text, sent: sent) }
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    private func remove(_ task: TaskItem) {
        if task.habitID != nil {
            habitToRemove = task
            askingAboutHabit = true
        } else {
            withAnimation { game.removeTask(task) }
        }
    }
}
