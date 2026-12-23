import SwiftUI

/// The evening journal and the comb of days it has filled.
struct JournalScreen: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var phase

    @AppStorage("journal.locked") private var locked = false
    @State private var unlocked = false
    @State private var sheet: SheetKind?
    @State private var monthsBack = 0

    private enum SheetKind: Identifiable {
        case flow(JournalFlow.Step)
        case day(String)

        var id: String {
            switch self {
            case .flow(let step): return "flow-\(step.rawValue)"
            case .day(let day): return day
            }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isShut { shut } else { page }
            }
            .background(TaskStyle.background(scheme).ignoresSafeArea())
            .navigationTitle(Text("Journal"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !isShut { lockButton }
                }
            }
        }
        .onChange(of: phase) { _, now in
            guard now != .active else { return }
            unlocked = false
            // A day being read is put away. A journal being written stays open, so no words are lost.
            if locked, case .some(.day) = sheet { sheet = nil }
        }
        .sheet(item: $sheet) { kind in
            switch kind {
            case .flow(let step):
                JournalFlow(entry: game.state.journalEntry(on: game.today), startAt: step)
                    .environmentObject(game)
            case .day(let day):
                JournalDayView(day: day).environmentObject(game)
            }
        }
    }

    private var page: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let frame = game.state.combFrames.first(where: { !$0.seen }) {
                    NewFrameBanner(frame: frame)
                }
                tonight
                comb
                CombShelf(firstMonth: firstMonth) { month in
                    monthsBack = JournalDates.monthsBetween(month, String(game.today.prefix(7)))
                }
                Text("Your entries stay on this phone and in its own backup. They are never sent anywhere else.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
    }

    // MARK: Lock

    private var isShut: Bool { locked && !unlocked }

    /// What stands in for the whole screen while it is locked.
    private var shut: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.fill")
                .font(.system(size: 44))
                .foregroundStyle(TaskStyle.accent)
                .accessibilityHidden(true)
            Button("Unlock") {
                Task { @MainActor in
                    if await JournalLock.authenticate() { unlocked = true }
                }
            }
            .buttonStyle(HoneyButtonStyle())
            .frame(width: 220)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Turns the lock on, or off once the owner has confirmed it is them.
    private var lockButton: some View {
        Button {
            if locked {
                Task { @MainActor in
                    if await JournalLock.authenticate() { locked = false }
                }
            } else {
                // Stays open until the app is left.
                unlocked = true
                locked = true
            }
        } label: {
            Image(systemName: locked ? "lock" : "lock.open")
        }
        .accessibilityLabel(locked ? Text("Turn off journal lock") : Text("Lock journal"))
    }

    // MARK: Tonight

    @ViewBuilder private var tonight: some View {
        let inBed = game.state.inBedSince != nil
        JournalCard {
            if let entry = game.state.journalEntry(on: game.today) {
                HStack {
                    Text("Tonight's entry").font(.headline)
                    Spacer()
                    Button("Edit") { sheet = .flow(.lookBack) }
                }
                JournalAnswers(entry: entry)
                Divider()
                if inBed {
                    bedStatus
                } else {
                    Text("The hive is still awake.").foregroundStyle(.secondary)
                    Button("Put the hive to bed") { sheet = .flow(.bed) }
                        .buttonStyle(HoneyButtonStyle())
                }
            } else {
                Text("How was today?").font(.headline)
                Text("Look back, plan tomorrow and put the hive to bed. It takes about two minutes and brings home around \(Int(Balance.nectar(for: .proven, plannedAhead: false))) nectar.")
                    .foregroundStyle(.secondary)
                if inBed { bedStatus }
                Button("Write tonight's journal") { sheet = .flow(.lookBack) }
                    .buttonStyle(HoneyButtonStyle())
            }
        }
    }

    private var bedStatus: some View {
        Label {
            if game.state.bedOnTime {
                Text("The hive is in bed, and the night shift is on.")
            } else {
                Text("The hive is in bed. Sleep well.")
            }
        } icon: {
            Image(systemName: "moon.stars.fill").foregroundStyle(TaskStyle.accent)
        }
    }

    // MARK: Comb

    /// The first month there can be an entry in, as "2026-12".
    private var firstMonth: String {
        let created = GameState.day(of: game.state.createdAt)
        let first = game.state.journal.map(\.day).min() ?? created
        return String(min(first, created).prefix(7))
    }

    private var comb: some View {
        let today = game.today
        let month = JournalMonth(of: today, monthsBack: monthsBack)
        let sealed = Set(game.state.journal.map(\.day))
        let progress = game.state.combProgress(month: month.key)
        let earned = game.state.combFrames.contains { $0.month == month.key }

        return JournalCard {
            Text("Journal Comb").font(.headline)
            HStack {
                Button { monthsBack += 1 } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .disabled(month.key <= firstMonth)
                .accessibilityLabel(Text("Earlier month"))
                Spacer()
                Text(month.title).font(.subheadline.weight(.semibold))
                Spacer()
                Button { monthsBack = max(0, monthsBack - 1) } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
                .disabled(monthsBack == 0)
                .accessibilityLabel(Text("Later month"))
            }
            JournalComb(days: month.days, sealed: sealed, today: today) { sheet = .day($0) }
            HStack(spacing: 4) {
                if progress.sealed == 0 {
                    Text("Each evening you write fills one cell with honey.")
                } else {
                    Text(verbatim: "\(progress.sealed)/\(progress.needed)")
                        .monospacedDigit()
                        .accessibilityLabel(Text("\(progress.sealed) of \(progress.needed) cells"))
                }
                if earned {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(TaskStyle.accent)
                        .accessibilityLabel(Text("Frame earned"))
                } else if monthsBack == 0 && progress.canEarn && !progress.isFull {
                    // Only this month's comb can still be filled.
                    HStack(spacing: 2) {
                        Text(verbatim: "+\(Balance.combFrameRoyalJelly)")
                        ResourceIcon(resource: .royalJelly, size: 13)
                    }
                    .padding(.leading, 6)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("+\(Balance.combFrameRoyalJelly) \(Art.Resource.royalJelly.name)"))
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
