import SwiftUI

/// The evening journal and the comb of days it has filled.
struct JournalScreen: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.scenePhase) private var scenePhase

    /// The journal can be kept behind Face ID.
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
        VStack(spacing: 0) {
            GameHeader(title: Text("Journal"))
                .overlay(alignment: .leading) { lockButton.padding(.leading, 12) }
            if locked && !unlocked {
                shut
            } else {
                ScrollView {
                    VStack(spacing: 14) {
                        if let frame = game.state.combFrames.first(where: { !$0.seen }) {
                            NewFrameBanner(frame: frame)
                        }
                        HStack(alignment: .top, spacing: 14) {
                            tonight
                            comb
                        }
                        CombShelf(firstMonth: firstMonth) { month in
                            withAnimation { monthsBack = max(0, JournalDates.monthsBetween(month, String(game.today.prefix(7)))) }
                        }
                    }
                    .padding(14)
                }
            }
        }
        .background(GameBackdrop())
        .onChange(of: scenePhase) { _, phase in
            // Leaving the app shuts a locked journal again. A half-written entry stays open.
            guard phase != .active, locked else { return }
            unlocked = false
            if case .day? = sheet { sheet = nil }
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

    // MARK: Lock

    private var lockButton: some View {
        Button {
            if locked {
                Task { if await JournalLock.authenticate() { locked = false; unlocked = true } }
            } else {
                locked = true
                unlocked = true
            }
        } label: {
            Image(systemName: locked ? "lock.fill" : "lock.open.fill").font(.system(size: 14, weight: .black))
        }
        .buttonStyle(ChunkyButtonStyle(color: locked ? GameUI.Palette.blue : GameUI.Palette.gray, size: .small))
        .accessibilityLabel(locked ? Text("Turn off journal lock") : Text("Lock journal with Face ID"))
    }

    /// What stands in for the journal while it is locked.
    private var shut: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill")
                .font(.system(size: 44, weight: .heavy))
                .foregroundStyle(GameUI.Palette.header)
                .accessibilityHidden(true)
            Button("Unlock") {
                Task { if await JournalLock.authenticate() { unlocked = true } }
            }
            .buttonStyle(ChunkyButtonStyle(size: .large))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Tonight

    @ViewBuilder private var tonight: some View {
        let inBed = game.state.inBedSince != nil
        JournalCard {
            if let entry = game.state.journalEntry(on: game.today) {
                HStack {
                    Text("Tonight").font(GameUI.font(20))
                    Spacer()
                    Button("Edit") { sheet = .flow(.lookBack) }
                        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, size: .small))
                }
                JournalAnswers(entry: entry)
                if inBed {
                    bedStatus
                } else {
                    Button("Go to bed") { sheet = .flow(.bed) }
                        .buttonStyle(ChunkyButtonStyle(size: .large, isWide: true))
                }
            } else {
                HStack(spacing: 14) {
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(GameUI.Palette.header)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Write tonight's journal")
                            .font(GameUI.font(20))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Amount(.nectar, Balance.nectar(for: .proven, plannedAhead: false), size: 24)
                    }
                }
                if inBed { bedStatus }
                Button("Write") { sheet = .flow(.lookBack) }
                    .buttonStyle(ChunkyButtonStyle(size: .large, isWide: true))
            }
        }
    }

    private var bedStatus: some View {
        HStack(spacing: 10) {
            Image(systemName: "moon.stars.fill")
                .foregroundStyle(GameUI.Palette.blue)
                .accessibilityHidden(true)
            Text("In bed")
            Spacer(minLength: 8)
            if game.state.bedOnTime { NightShiftBadge(size: 18) }
        }
        .font(GameUI.font(18))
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
        let count = month.days.filter { sealed.contains($0) }.count
        let progress = game.state.combProgress(month: month.key)
        let earned = game.state.combFrames.contains { $0.month == month.key }

        return JournalCard {
            HStack(spacing: 6) {
                Button { monthsBack += 1 } label: {
                    Image(systemName: "chevron.left").font(.system(size: 16, weight: .black))
                }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey, size: .small))
                .disabled(month.key <= firstMonth)
                .accessibilityLabel(Text("Earlier month"))
                Spacer(minLength: 0)
                Text(verbatim: JournalDates.shortMonthTitle(month.key)).font(GameUI.font(18)).lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityLabel(Text(verbatim: month.title))
                GameChip {
                    Text(verbatim: "\(count)/\(month.days.count)")
                    // What filling this month's comb pays, while it can still be filled.
                    if earned {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(GameUI.Palette.green)
                    } else if monthsBack == 0, progress.canEarn, progress.needed - progress.sealed <= month.days.filter({ $0 >= today }).count {
                        Image(systemName: "arrow.right")
                        Amount(.royalJelly, Double(Balance.combFrameRoyalJelly), size: 14)
                    }
                }
                    .fixedSize()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(count) of \(month.days.count) days written"))
                Spacer(minLength: 0)
                Button { monthsBack = max(0, monthsBack - 1) } label: {
                    Image(systemName: "chevron.right").font(.system(size: 16, weight: .black))
                }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey, size: .small))
                .disabled(monthsBack == 0)
                .accessibilityLabel(Text("Later month"))
            }
            JournalComb(days: month.days, sealed: sealed, today: today) { sheet = .day($0) }
                // As large as fits above the tabs.
                .frame(maxWidth: 270)
                .frame(maxWidth: .infinity)
        }
    }
}
