import SwiftUI

/// The evening journal and the comb of days it has filled.
struct JournalScreen: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.colorScheme) private var scheme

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
            ScrollView {
                VStack(spacing: 20) {
                    tonight
                    comb
                    Text("Your entries stay on this phone and in its own backup. They are never sent anywhere else.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
            }
            .background(TaskStyle.background(scheme).ignoresSafeArea())
            .navigationTitle(Text("Journal"))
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
        let count = month.days.filter { sealed.contains($0) }.count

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
            Group {
                switch count {
                case 0: Text("Each evening you write fills one cell with honey.")
                case 1: Text("1 cell filled this month.")
                default: Text("\(count) cells filled this month.")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
