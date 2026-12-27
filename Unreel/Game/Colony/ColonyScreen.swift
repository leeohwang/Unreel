import SwiftUI

/// The worker bees by job, and how old they are.
struct ColonyScreen: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var height

    private let columns = [GridItem(.adaptive(minimum: 72), spacing: 10, alignment: .top)]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                GameHeader(title: Text("Colony")) { dismiss() }
                    .overlay(alignment: .leading) { guideButton.padding(.leading, 12) }
                ScrollView {
                    content.padding(16)
                }
            }
            .background(GameUI.Palette.panel.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// Side by side on a phone held sideways, stacked when upright.
    @ViewBuilder
    private var content: some View {
        let ages = game.state.beeAges()
        if height == .compact {
            HStack(alignment: .top, spacing: 14) {
                AgeStrip(ages: ages, barHeight: 178).frame(width: 270)
                tiles
            }
        } else {
            VStack(spacing: 14) {
                AgeStrip(ages: ages, barHeight: 60)
                tiles
            }
        }
    }

    private var guideButton: some View {
        NavigationLink {
            FieldGuideScreen()
                .toolbar(.hidden, for: .navigationBar)
        } label: {
            Image(systemName: "book.fill")
        }
        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.honey, size: .small))
        .overlay(alignment: .topTrailing) {
            if !game.state.unreadGuideIDs.isEmpty { UnreadDot().offset(x: 4, y: -4) }
        }
        .accessibilityLabel(Text("Field guide"))
    }

    private var tiles: some View {
        let roster = game.state.roster()
        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(BeeRole.ladderOrder, id: \.self) { role in tile(role, roster) }
        }
    }

    @ViewBuilder
    private func tile(_ role: BeeRole, _ roster: Roster) -> some View {
        let isOpen = roster.isOpen(role)
        let look = RoleTile(role: role, count: roster.count(role), room: roster.room(role), isOpen: isOpen)
        if game.state.hasDiscovered(role.guideID) {
            NavigationLink {
                FieldGuideScreen(focus: role.guideID)
                    .toolbar(.hidden, for: .navigationBar)
            } label: {
                look
            }
            .buttonStyle(TileStyle(color: GameUI.Palette.tile))
            .opacity(isOpen ? 1 : 0.5)
            .overlay(alignment: .topTrailing) {
                if game.state.unreadGuideIDs.contains(role.guideID) { UnreadDot().offset(x: 3, y: -3) }
            }
            .accessibilityHint(Text("Opens the field guide."))
        } else {
            look
                .background { ChunkySlab(color: GameUI.Palette.tile, radius: 14, lip: 5) }
                .padding(.bottom, 5)
                .opacity(isOpen ? 1 : 0.5)
        }
    }
}

/// One job: its glyph, its name, and how many bees have it out of how many could.
/// The slab behind it comes from the button.
private struct RoleTile: View {
    let role: BeeRole
    let count: Int
    let room: Int?
    let isOpen: Bool

    var body: some View {
        VStack(spacing: 3) {
            RoleGlyph(role: role, size: 72)
                // Into the tile's side padding, or the tiles would be wider than their columns.
                .padding(.horizontal, -4)
            Text(verbatim: role.name)
                .font(GameUI.font(12))
                // A long name shrinks to fit; its tile must not.
                .frame(height: 15)
            Group {
                if isOpen {
                    Text(verbatim: amount)
                } else {
                    Image(systemName: "lock.fill")
                }
            }
            .font(GameUI.font(17))
            .frame(height: 21)
        }
        .foregroundStyle(Art.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: role.name))
        .accessibilityValue(spoken)
    }

    private var amount: String {
        guard let room else { return "\(count)" }
        return "\(count)/\(room)"
    }

    private var spoken: Text {
        guard isOpen else { return Text("Locked") }
        guard let room else { return Text(verbatim: "\(count)") }
        return Text("\(count) of \(room)")
    }
}

/// A worker's life from hatching to her last day, with the bees standing on it by age.
private struct AgeStrip: View {
    let ages: [(age: Int, count: Int)]
    let barHeight: CGFloat

    /// One step of the ladder, in days: from `from` up to but not including `to`.
    private struct Step: Identifiable {
        let from: Int
        let to: Int
        let roles: [BeeRole]
        var id: Int { from }
        /// Foragers far outnumber the scouts they share a step with.
        var tint: Color { (roles.contains(.forager) ? .forager : roles.first)?.tint ?? .gray }
    }

    private static let steps: [Step] = {
        let ladder = Balance.roleLadder
        return ladder.indices.map { i in
            Step(from: ladder[i].fromDay,
                 to: i + 1 < ladder.count ? ladder[i + 1].fromDay : Balance.lifespanDays,
                 roles: ladder[i].roles)
        }
    }()

    /// Bees by day of life. The very oldest stand on the last day.
    private var counts: [Int] {
        var days = [Int](repeating: 0, count: Balance.lifespanDays)
        for item in ages { days[min(max(item.age, 0), days.count - 1)] += item.count }
        return days
    }

    var body: some View {
        VStack(spacing: 3) {
            histogram.frame(height: barHeight)
            GeometryReader { proxy in
                let day = proxy.size.width / CGFloat(Balance.lifespanDays)
                HStack(spacing: 0) {
                    ForEach(Self.steps) { step in segment(step, width: day * CGFloat(step.to - step.from)) }
                }
            }
            .frame(height: 34)
        }
        .gamePanel(padding: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Bees by age in days"))
        .accessibilityValue(Text(verbatim: spoken))
    }

    private func segment(_ step: Step, width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 2) {
                ForEach(step.roles, id: \.self) { role in
                    Image(systemName: role.symbol).font(.system(size: step.roles.count > 1 ? 7.5 : 9, weight: .heavy))
                }
            }
            .foregroundStyle(Art.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 18)
            .background(step.tint, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 1.5))
            .padding(.trailing, 1)
            Text(verbatim: "\(step.from)")
                .font(GameUI.font(11))
        }
        .frame(width: width, alignment: .leading)
    }

    private var histogram: some View {
        let counts = self.counts
        // A few bees should look like a few, so the scale never starts below three.
        let top = CGFloat(max(counts.max() ?? 0, 3))
        return Canvas { context, area in
            let day = area.width / CGFloat(counts.count)
            for step in Self.steps {
                for age in step.from..<step.to where counts[age] > 0 {
                    let height = max(4, area.height * CGFloat(counts[age]) / top)
                    let bar = CGRect(x: CGFloat(age) * day + 1, y: area.height - height, width: max(day - 2, 2), height: height)
                    let shape = Path(roundedRect: bar, cornerRadius: 2)
                    context.fill(shape, with: .color(step.tint))
                    context.stroke(shape, with: .color(GameUI.Palette.edge), lineWidth: 1)
                }
            }
        }
    }

    private var spoken: String {
        let counts = self.counts
        return Self.steps.map { step in
            "\(step.from)-\(step.to - 1): \(counts[step.from..<step.to].reduce(0, +))"
        }.joined(separator: ", ")
    }
}
