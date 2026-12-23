import SwiftUI

/// Details of one structure on the comb: its level, its upgrade, and moving it.
struct StructureSheet: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    @Environment(\.dismiss) private var dismiss
    let structureID: UUID

    private var structure: Structure? { game.state.structure(structureID) }

    var body: some View {
        ScrollViewReader { scroller in
            ScrollView {
                if let structure {
                    details(structure)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                        .padding(.top, 8)
                }
            }
            // A tutorial's button may be below the fold.
            .task(id: spotlit) {
                guard let spotlit else { return }
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard !Task.isCancelled else { return }
                withAnimation { scroller.scrollTo(spotlit, anchor: .bottom) }
            }
        }
        // It was taken away while the sheet was open.
        .onChange(of: structure == nil) { _, isGone in if isGone { dismiss() } }
    }

    /// The button a tutorial points at.
    private var spotlit: HiveControl? {
        [.finishNow(structureID), .upgrade(structureID)].first { guide.isSpotlit($0) }
    }

    private func details(_ structure: Structure) -> some View {
        let kind = structure.kind
        return VStack(alignment: .leading, spacing: 18) {
            header(structure)
            Text(verbatim: kind.blurb)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if kind.isInstant {
                EmptyView()
            } else if let build = game.state.build(for: structure.id) {
                gains(title: Text("What level \(build.toLevel) gives"), kind, from: structure.level, to: build.toLevel)
                progress(build, of: structure)
            } else if structure.level < Balance.maxLevel(kind) {
                gains(title: Text("What level \(structure.level + 1) gives"), kind, from: structure.level, to: structure.level + 1)
                upgrade(structure)
            } else {
                Text("This chamber is at its highest level.")
                    .font(.headline)
            }
            placeButtons(structure)
        }
    }

    private func header(_ structure: Structure) -> some View {
        HStack(spacing: 14) {
            StructureIcon(kind: structure.kind, level: structure.level, variant: structure.variant ?? 0)
                .frame(width: 72, height: 72)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: HiveText.name(structure.kind, variant: structure.variant)).font(.title2.bold())
                if !structure.kind.isInstant {
                    (structure.level == 0 ? Text("Being built") : Text("Level \(structure.level) of \(Balance.maxLevel(structure.kind))"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Moving and removing

    private func placeButtons(_ structure: Structure) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    guide.startMoving(structure.id)
                } label: {
                    Label("Move", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                        .frame(maxWidth: .infinity)
                }
                .disabled(!guide.allows(.move(structure.id)))
                .hiveSpotlight(guide.isSpotlit(.move(structure.id)), cornerRadius: 10)
                if structure.kind.isInstant {
                    Button(role: .destructive) {
                        guard game.remove(structure) else { return }
                        guide.events.send(.removed(structure.kind))
                        dismiss()
                    } label: {
                        Label("Remove", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!guide.allows(.remove(structure.id)))
                }
            }
            .buttonStyle(.bordered)
            if structure.kind.isInstant {
                let back = Balance.cost(structure.kind, toLevel: 1).honey / 2
                Text("Removing it gives back \(HiveFormat.number(back)) honey.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Text("Moving is free, also while builders are at work.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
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

    private func gainRows(_ kind: StructureKind, from a: Int, to b: Int) -> [Gain] {
        func whole(_ value: Double) -> String { HiveFormat.whole(value) }
        switch kind {
        case .queensChamber:
            var rows = [Gain(id: 0, label: Text("Highest level for other chambers"), now: "\(a)", next: "\(b)")]
            for (i, other) in StructureKind.allCases.enumerated() {
                let before = Balance.maxCount(other, chamberLevel: a), after = Balance.maxCount(other, chamberLevel: b)
                if after > before {
                    rows.append(Gain(id: i + 1, label: Text("\(other.name) allowed"), now: "\(before)", next: "\(after)"))
                }
            }
            return rows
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
        case .pollenPantry:
            return [Gain(id: 0, label: Text("Extra room for pollen"), now: whole(Balance.pantryPollen(level: a)),
                         next: whole(Balance.pantryPollen(level: b)))]
        case .guardPost:
            return [Gain(id: 0, label: Text("Guard strength"), now: "\(a)", next: "\(b)")]
        case .wall, .decoration:
            return []
        }
    }

    private func gains(title: Text, _ kind: StructureKind, from a: Int, to b: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            title.font(.headline)
            ForEach(gainRows(kind, from: a, to: b)) { gain in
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

    private func upgrade(_ structure: Structure) -> some View {
        let next = structure.level + 1
        let cost = Balance.cost(structure.kind, toLevel: next)
        let block = game.state.upgradeBlock(structure.id)
        return VStack(alignment: .leading, spacing: 12) {
            HiveCost(honey: cost.honey, seconds: cost.seconds)
            if let faster = fasterTime(structure.kind, toLevel: next, cost.seconds) {
                Text("At the hive's current speed it will take about \(HiveFormat.duration(faster)).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let block {
                Text(verbatim: HiveText.reason(block, for: structure.kind))
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HiveBigButton(title: Text("Upgrade to level \(next)"), isOn: block == nil && guide.allows(.upgrade(structure.id))) {
                guard game.upgrade(structure) == nil else { return }
                guide.events.send(.upgradeStarted(structure.id))
            }
            .hiveSpotlight(guide.isSpotlit(.upgrade(structure.id)))
            .hiveFrame(.upgrade(structure.id), inSheet: true)
            .id(HiveControl.upgrade(structure.id))
        }
    }

    /// The real time a build started now would take, when vigor or the night shift shortens it.
    private func fasterTime(_ kind: StructureKind, toLevel level: Int, _ seconds: TimeInterval) -> TimeInterval? {
        let trial = Build(kind: kind, toLevel: level, startedAt: game.state.clock,
                          totalWork: seconds, remainingWork: seconds)
        let real = game.state.projectedFinish(of: trial).timeIntervalSince(game.state.clock)
        return real < seconds * 0.97 ? real : nil
    }

    private func progress(_ build: Build, of structure: Structure) -> some View {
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
            if game.state.royalJelly > 0 || guide.finishesForFree {
                Button {
                    game.finishNow(build, free: guide.finishesForFree)
                } label: {
                    HStack(spacing: 6) {
                        ResourceIcon(resource: .royalJelly)
                        guide.finishesForFree ? Text("Finish now (free)") : Text("Finish now (1 royal jelly)")
                    }
                    .font(.headline)
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .tint(Art.Resource.royalJelly.color)
                .disabled(!guide.allows(.finishNow(structure.id)))
                .hiveSpotlight(guide.isSpotlit(.finishNow(structure.id)), cornerRadius: 10)
                .hiveFrame(.finishNow(structure.id), inSheet: true)
                .id(HiveControl.finishNow(structure.id))
            }
        }
    }
}
