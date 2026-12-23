import SwiftUI

/// Details of one structure, with its upgrade.
struct StructureSheet: View {
    @EnvironmentObject private var game: GameStore
    let kind: StructureKind

    private var level: Int { game.state.level(kind) }
    private var next: Int { level + 1 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                Text(kind.blurb)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let build = game.state.builds.first(where: { $0.kind == kind }) {
                    gains(title: Text("What level \(build.toLevel) gives"), from: level, to: build.toLevel)
                    progress(build)
                } else if level < Balance.maxLevel {
                    gains(title: Text("What level \(next) gives"), from: level, to: next)
                    upgrade
                } else {
                    Text("This chamber is at its highest level.")
                        .font(.headline)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .padding(.top, 8)
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            icon
                .frame(width: 60, height: 54)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.name).font(.title2.bold())
                (level == 0 ? Text("Not built yet") : Text("Level \(level) of \(Balance.maxLevel)"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var icon: some View {
        if Art.hasImage(Art.imageName(kind)) {
            Image(Art.imageName(kind)).resizable().scaledToFit()
        } else {
            ZStack {
                HexShape().fill(Art.color(kind))
                Image(systemName: Art.symbol(kind))
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Art.ink)
            }
        }
    }

    // MARK: What the next level gives

    private struct Gain: Identifiable {
        let id: Int
        let label: Text
        let now: String
        let next: String
    }

    private func gainRows(from a: Int, to b: Int) -> [Gain] {
        func whole(_ value: Double) -> String { HiveFormat.whole(value) }
        switch kind {
        case .queensChamber:
            return [Gain(id: 0, label: Text("Highest level for other chambers"), now: "\(a)", next: "\(b)")]
        case .broodNursery:
            return [
                Gain(id: 0, label: Text("Room for bees"), now: "\(Balance.beeCap(nurseryLevel: a))",
                     next: "\(Balance.beeCap(nurseryLevel: b))"),
                Gain(id: 1, label: Text("Room for pollen"), now: whole(Balance.pollenCap(nurseryLevel: a)),
                     next: whole(Balance.pollenCap(nurseryLevel: b))),
                Gain(id: 2, label: Text("New bees per hour, with pollen"),
                     now: HiveFormat.number(Balance.hatchPerHourPerNurseryLevel * Double(a)),
                     next: HiveFormat.number(Balance.hatchPerHourPerNurseryLevel * Double(b))),
            ]
        case .nectarCells:
            return [Gain(id: 0, label: Text("Room for nectar"), now: whole(Balance.nectarCap(cellsLevel: a)),
                         next: whole(Balance.nectarCap(cellsLevel: b)))]
        case .ripeningGallery:
            func rate(_ level: Int) -> String {
                HiveFormat.number(Balance.baseRipenPerHour * (1 + Balance.ripenBonusPerGalleryLevel * Double(level)))
            }
            return [Gain(id: 0, label: Text("Nectar ripened per hour"), now: rate(a), next: rate(b))]
        case .honeyStores:
            return [Gain(id: 0, label: Text("Room for honey"), now: whole(Balance.honeyCap(storesLevel: a)),
                         next: whole(Balance.honeyCap(storesLevel: b)))]
        case .waxWorks:
            return [Gain(id: 0, label: Text("Builder teams"), now: "\(Balance.builderTeams(waxWorksLevel: a))",
                         next: "\(Balance.builderTeams(waxWorksLevel: b))")]
        }
    }

    private func gains(title: Text, from a: Int, to b: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            title.font(.headline)
            ForEach(gainRows(from: a, to: b)) { gain in
                HStack {
                    gain.label
                    Spacer()
                    Text(verbatim: gain.now).foregroundStyle(.secondary)
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("becomes"))
                    Text(verbatim: gain.next).bold()
                }
                .font(.subheadline.monospacedDigit())
                .accessibilityElement(children: .combine)
            }
        }
        .padding(14)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: Building

    private var upgrade: some View {
        let cost = Balance.cost(kind, toLevel: next)
        let block = game.state.buildBlock(kind)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 20) {
                HStack(spacing: 6) {
                    ResourceIcon(resource: .honey)
                    Text("\(HiveFormat.whole(cost.honey)) honey")
                }
                Label {
                    Text(verbatim: HiveFormat.duration(cost.seconds))
                } icon: {
                    Image(systemName: "clock.fill").foregroundStyle(.secondary)
                }
                .accessibilityLabel(Text("Build time: \(HiveFormat.duration(cost.seconds))"))
            }
            .font(.subheadline.weight(.semibold))

            if let faster = fasterTime(cost.seconds) {
                Text("At the hive's current speed it will take about \(HiveFormat.duration(faster)).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let block {
                explanation(block)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                game.startBuild(kind)
            } label: {
                (level == 0 ? Text("Build") : Text("Upgrade to level \(next)"))
                    .font(.headline)
                    .foregroundStyle(block == nil ? Art.ink : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Art.Resource.honey.color)
            .disabled(block != nil)
        }
    }

    /// The real time a build started now would take, when vigor or the night shift shortens it.
    private func fasterTime(_ seconds: TimeInterval) -> TimeInterval? {
        let trial = Build(kind: kind, toLevel: next, startedAt: game.state.clock,
                          totalWork: seconds, remainingWork: seconds)
        let real = game.state.projectedFinish(of: trial).timeIntervalSince(game.state.clock)
        return real < seconds * 0.97 ? real : nil
    }

    private func explanation(_ block: GameState.BuildBlock) -> Text {
        switch block {
        case .maxLevel:
            return Text("This chamber is at its highest level.")
        case .building:
            return Text("Builders are already working here.")
        case .noFreeBuilders:
            return Text("All your builders are busy. You can start when a team is free.")
        case .notEnoughHoney(let short):
            return Text("You need \(Int(short.rounded(.up)).formatted()) more honey.")
        case .needsChamber(let level):
            return Text("The Queen's Chamber must reach level \(level) first.")
        case .needs(let missing):
            let list = StructureKind.allCases.compactMap { kind -> String? in
                guard let level = missing[kind] else { return nil }
                return String(localized: "\(kind.name) level \(level)")
            }
            return Text("The Queen's Chamber needs these first: \(list.formatted(.list(type: .and))).")
        }
    }

    private func progress(_ build: Build) -> some View {
        let finish = game.state.projectedFinish(of: build)
        let done = 1 - build.remainingWork / max(build.totalWork, 1)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Builders are working on level \(build.toLevel).")
                .font(.headline)
            ProgressView(value: min(max(done, 0), 1))
                .tint(Art.Resource.honey.color)
                .accessibilityLabel(Text("Build progress"))
            // The game refreshes every second, but the clock ticks even if it doesn't.
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                Text("Time left: \(HiveFormat.timeLeft(until: finish))")
                    .font(.subheadline.monospacedDigit())
            }
            if game.state.royalJelly > 0 {
                Button {
                    game.finishNow(build)
                } label: {
                    HStack(spacing: 6) {
                        ResourceIcon(resource: .royalJelly)
                        Text("Finish now (1 royal jelly)")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .tint(Art.Resource.royalJelly.color)
            }
        }
    }
}
