import SwiftUI

/// The worker bees by job, and how old they are.
struct ColonyScreen: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.adaptive(minimum: 84), spacing: 10, alignment: .top)]

    var body: some View {
        let roster = game.state.roster()
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    AgeStrip(ages: game.state.beeAges())
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(BeeRole.ladderOrder, id: \.self) { role in tile(role, roster) }
                    }
                }
                .padding(16)
            }
            .navigationTitle(Text("Colony"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        FieldGuideList()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "book.fill")
                            if !game.state.unreadGuideIDs.isEmpty { UnreadDot() }
                        }
                    }
                    .accessibilityLabel(Text("Field guide"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    @ViewBuilder
    private func tile(_ role: BeeRole, _ roster: Roster) -> some View {
        let look = RoleTile(role: role, count: roster.count(role), room: roster.room(role),
                            isOpen: roster.isOpen(role),
                            isUnread: game.state.unreadGuideIDs.contains(role.guideID))
        if game.state.hasDiscovered(role.guideID) {
            NavigationLink {
                FieldGuideList(focus: role.guideID)
            } label: {
                look
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens the field guide."))
        } else {
            look
        }
    }
}

/// One job: its glyph, its name, and how many bees have it out of how many could.
private struct RoleTile: View {
    let role: BeeRole
    let count: Int
    let room: Int?
    let isOpen: Bool
    let isUnread: Bool

    var body: some View {
        VStack(spacing: 4) {
            RoleGlyph(role: role, size: 46)
            Text(verbatim: role.name)
                .font(.caption.weight(.bold))
            if isOpen {
                Text(verbatim: amount)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
            } else {
                Image(systemName: "lock.fill").font(.subheadline)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 6)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .opacity(isOpen ? 1 : 0.45)
        .overlay(alignment: .topTrailing) {
            if isUnread { UnreadDot().padding(8) }
        }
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

    /// One step of the ladder, in days: from `from` up to but not including `to`.
    private struct Step: Identifiable {
        let from: Int
        let to: Int
        let roles: [BeeRole]
        var id: Int { from }
        var tint: Color { roles.first?.tint ?? .gray }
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
            histogram.frame(height: 40)
            GeometryReader { proxy in
                let day = proxy.size.width / CGFloat(Balance.lifespanDays)
                HStack(spacing: 0) {
                    ForEach(Self.steps) { step in segment(step, width: day * CGFloat(step.to - step.from)) }
                }
            }
            .frame(height: 34)
        }
        .padding(12)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Bees by age in days"))
        .accessibilityValue(Text(verbatim: spoken))
    }

    private func segment(_ step: Step, width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 3) {
                ForEach(step.roles, id: \.self) { role in
                    Image(systemName: role.symbol).font(.system(size: 9, weight: .bold))
                }
            }
            .foregroundStyle(Art.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 16)
            .background(step.tint, in: RoundedRectangle(cornerRadius: 4))
            .padding(.trailing, 1)
            Text(verbatim: "\(step.from)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(width: width, alignment: .leading)
    }

    private var histogram: some View {
        let counts = self.counts
        // A few bees should look like a few, so the scale never starts below five.
        let top = CGFloat(max(counts.max() ?? 0, 5))
        return Canvas { context, area in
            let day = area.width / CGFloat(counts.count)
            for step in Self.steps {
                for age in step.from..<step.to where counts[age] > 0 {
                    let height = max(4, area.height * CGFloat(counts[age]) / top)
                    let bar = CGRect(x: CGFloat(age) * day + 1, y: area.height - height, width: max(day - 2, 2), height: height)
                    context.fill(Path(roundedRect: bar, cornerRadius: 2), with: .color(step.tint))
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
