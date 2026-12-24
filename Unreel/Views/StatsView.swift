import Charts
import SwiftUI

struct StatsView: View {
    @EnvironmentObject private var stats: StatsStore
    @EnvironmentObject private var rulesStore: RulesStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// True when pushed inside Settings' navigation stack (a back arrow instead of the X).
    var embedded = false

    private var columns: AnyLayout {
        verticalSizeClass == .compact
            ? AnyLayout(HStackLayout(alignment: .top, spacing: 14))
            : AnyLayout(VStackLayout(spacing: 14))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                columns {
                    VStack(spacing: 14) {
                        todayCard
                        allTimeCard
                    }
                    .frame(maxWidth: .infinity)
                    chartCard
                }
                .padding(14)
            }
        }
        .background(GameBackdrop())
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private var header: some View {
        if embedded {
            GameHeader(title: Text("Your stats"))
                .overlay(alignment: .leading) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left").font(.system(size: 14, weight: .black))
                    }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey, size: .small))
                    .accessibilityLabel(Text("Back"))
                    .padding(.leading, 12)
                }
        } else {
            GameHeader(title: Text("Your stats"), onClose: { dismiss() })
        }
    }

    private var todayCard: some View {
        JournalCard {
            HStack(spacing: 12) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundStyle(GameUI.Palette.red)
                Text(verbatim: "\(stats.today.totalBlocked)")
                    .font(GameUI.font(48))
                    .monospacedDigit()
                Text("Blocked today")
                    .font(GameUI.font(16))
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Reels and Explore visits blocked today"))
            .accessibilityValue(Text(verbatim: "\(stats.today.totalBlocked)"))
            GameFactRow(symbol: "hourglass", color: GameUI.Palette.green, title: Text("Time saved (estimate)"),
                        value: Text(verbatim: minutesText(saved(stats.today.totalBlocked))))
                .accessibilityHint(Text("The estimate assumes each blocked visit would have cost about \(Int(rulesStore.rules.minutesPerBlockedVisit)) minutes of scrolling."))
            GameFactRow(symbol: "clock.fill", color: GameUI.Palette.blue, title: Text("Time in app today"),
                        value: Text(verbatim: minutesText(stats.today.secondsUsed / 60)))
        }
    }

    private var allTimeCard: some View {
        JournalCard {
            GameFactRow(symbol: "hand.raised.fill", color: GameUI.Palette.red, title: Text("Blocked all time"),
                        value: Text(verbatim: "\(stats.allTimeBlocked)"))
            GameFactRow(symbol: "hourglass", color: GameUI.Palette.green, title: Text("Time saved all time"),
                        value: Text(verbatim: minutesText(saved(stats.allTimeBlocked))))
        }
    }

    private var chartCard: some View {
        JournalCard {
            Text("Last 7 days").font(GameUI.font(18))
                .accessibilityAddTraits(.isHeader)
            Chart(stats.recentDays(7)) { item in
                BarMark(
                    x: .value("Day", item.date, unit: .day),
                    y: .value("Blocked", item.stats.totalBlocked)
                )
                .foregroundStyle(GameUI.Palette.honey)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow))
                        .font(GameUI.font(12))
                        .foregroundStyle(Art.ink)
                }
            }
            .chartYAxis {
                AxisMarks { _ in
                    AxisGridLine()
                        .foregroundStyle(Art.ink.opacity(0.2))
                    AxisValueLabel()
                        .font(GameUI.font(12))
                        .foregroundStyle(Art.ink)
                }
            }
            .frame(height: 160)
        }
    }

    private func saved(_ blocked: Int) -> Int {
        Int(Double(blocked) * rulesStore.rules.minutesPerBlockedVisit)
    }

    private func minutesText(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }
}
