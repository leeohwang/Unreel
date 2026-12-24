import SwiftUI

/// Details of one structure on the comb: its level, its upgrade, and moving it.
struct StructureSheet: View {
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    @Environment(\.dismiss) private var dismiss
    let structureID: UUID

    private var structure: Structure? { game.state.structure(structureID) }

    var body: some View {
        VStack(spacing: 0) {
            GameHeader(title: Text(verbatim: structure.map { HiveText.name($0.kind, variant: $0.variant) } ?? "")) { dismiss() }
            ScrollViewReader { scroller in
                ScrollView {
                    if let structure {
                        details(structure)
                            .padding(16)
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
        }
        .background(GameUI.Palette.panel.ignoresSafeArea())
        // It was taken away while the sheet was open.
        .onChange(of: structure == nil) { _, isGone in if isGone { dismiss() } }
    }

    /// The button a tutorial points at.
    private var spotlit: HiveControl? {
        [.finishNow(structureID), .upgrade(structureID)].first { guide.isSpotlit($0) }
    }

    private func details(_ structure: Structure) -> some View {
        let kind = structure.kind
        let build = game.state.build(for: structure.id)
        // What it is on the left, what it can become on the right.
        return HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 14) {
                header(structure).gamePanel()
                placeButtons(structure)
            }
            .frame(maxWidth: 320)
            if let build {
                VStack(spacing: 14) {
                    gains(kind, from: structure.level, to: build.toLevel)
                    progress(build, of: structure)
                }
            } else if !kind.isInstant, structure.level < Balance.maxLevel(kind) {
                VStack(spacing: 14) {
                    gains(kind, from: structure.level, to: structure.level + 1)
                    upgrade(structure)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The picture, and the level as a number and a row of cells.
    private func header(_ structure: Structure) -> some View {
        let top = Balance.maxLevel(structure.kind)
        return HStack(spacing: 14) {
            StructureIcon(kind: structure.kind, level: structure.level, variant: structure.variant ?? 0)
                .frame(width: 88, height: 88)
                .accessibilityHidden(true)
            if !structure.kind.isInstant {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Level \(max(structure.level, 1))").font(GameUI.font(22))
                    HStack(spacing: 4) {
                        ForEach(0..<top, id: \.self) { step in
                            ZStack {
                                HexShape().fill(step < structure.level ? GameUI.Palette.honey : GameUI.Palette.tile)
                                HexShape().stroke(GameUI.Palette.edge, lineWidth: 2)
                            }
                            .frame(width: 20, height: 19)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(structure.level == 0 ? Text("Being built") : Text("Level \(structure.level) of \(top)"))
                Spacer(minLength: 0)
                if structure.level >= top {
                    GameChip { Text("Max") }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: structure.kind.isInstant ? .center : .leading)
    }

    // MARK: Moving and removing

    private func placeButtons(_ structure: Structure) -> some View {
        HStack(spacing: 10) {
            Button {
                guide.startMoving(structure.id)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                    Text("Move")
                }
            }
            .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue, isWide: true))
            .disabled(!guide.allows(.move(structure.id)))
            .accessibilityLabel(Text("Move"))
            .hiveSpotlight(guide.isSpotlit(.move(structure.id)), cornerRadius: 13)
            if structure.kind.isInstant {
                let back = Balance.cost(structure.kind, toLevel: 1).honey / 2
                Button(role: .destructive) {
                    guard game.remove(structure) else { return }
                    guide.events.send(.removed(structure.kind))
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Text("Remove")
                        Amount(.honey, back, size: 17)
                    }
                }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.red, isWide: true))
                .disabled(!guide.allows(.remove(structure.id)))
                .accessibilityLabel(Text("Remove"))
                .accessibilityHint(Text("Removing it gives back \(HiveFormat.number(back)) honey."))
            }
        }
    }

    // MARK: What the next level gives

    private enum GainIcon {
        case resource(Art.Resource)
        /// Nectar turning into honey.
        case ripening
        case symbol(String)
        case structure(StructureKind)
    }

    private struct Gain: Identifiable {
        let id: Int
        let icon: GainIcon
        /// Only spoken.
        let label: Text
        let now: String
        let next: String
    }

    private func gainRows(_ kind: StructureKind, from a: Int, to b: Int) -> [Gain] {
        func whole(_ value: Double) -> String { HiveFormat.whole(value) }
        switch kind {
        case .queensChamber:
            var rows = [Gain(id: 0, icon: .symbol("arrow.up.circle.fill"), label: Text("Highest level for other chambers"), now: "\(a)", next: "\(b)")]
            for (i, other) in StructureKind.allCases.enumerated() {
                let before = Balance.maxCount(other, chamberLevel: a), after = Balance.maxCount(other, chamberLevel: b)
                if after > before {
                    rows.append(Gain(id: i + 1, icon: .structure(other), label: Text("\(other.name) allowed"), now: "\(before)", next: "\(after)"))
                }
            }
            return rows
        case .broodNursery:
            return [
                Gain(id: 0, icon: .resource(.bees), label: Text("Room for bees"), now: "\(Balance.beeCap(nurseryLevel: a))",
                     next: "\(Balance.beeCap(nurseryLevel: b))"),
                Gain(id: 1, icon: .resource(.pollen), label: Text("Room for pollen"), now: whole(Balance.pollenCap(nurseryLevel: a)),
                     next: whole(Balance.pollenCap(nurseryLevel: b))),
                Gain(id: 2, icon: .resource(.bees), label: Text("New bees per hour, with pollen"),
                     now: "+" + HiveFormat.number(Balance.hatchPerHourPerNurseryLevel * Double(a)) + "/h",
                     next: "+" + HiveFormat.number(Balance.hatchPerHourPerNurseryLevel * Double(b)) + "/h"),
            ]
        case .nectarCells:
            return [Gain(id: 0, icon: .resource(.nectar), label: Text("Room for nectar"), now: whole(Balance.nectarCap(cellsLevel: a)),
                         next: whole(Balance.nectarCap(cellsLevel: b)))]
        case .ripeningGallery:
            func rate(_ level: Int) -> String {
                HiveFormat.number(Balance.baseRipenPerHour * (1 + Balance.ripenBonusPerGalleryLevel * Double(level))) + "/h"
            }
            return [Gain(id: 0, icon: .ripening, label: Text("Nectar ripened per hour"), now: rate(a), next: rate(b))]
        case .honeyStores:
            return [Gain(id: 0, icon: .resource(.honey), label: Text("Room for honey"), now: whole(Balance.honeyCap(storesLevel: a)),
                         next: whole(Balance.honeyCap(storesLevel: b)))]
        case .waxWorks:
            return [Gain(id: 0, icon: .symbol("hammer.fill"), label: Text("Builder teams"), now: "\(Balance.builderTeams(waxWorksLevel: a))",
                         next: "\(Balance.builderTeams(waxWorksLevel: b))")]
        case .pollenPantry:
            return [Gain(id: 0, icon: .resource(.pollen), label: Text("Extra room for pollen"), now: whole(Balance.pantryPollen(level: a)),
                         next: whole(Balance.pantryPollen(level: b)))]
        case .guardPost:
            return [Gain(id: 0, icon: .symbol("shield.fill"), label: Text("Guard strength"), now: "\(a)", next: "\(b)")]
        case .wall, .decoration:
            return []
        }
    }

    private func gains(_ kind: StructureKind, from a: Int, to b: Int) -> some View {
        let rows = gainRows(kind, from: a, to: b)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: max(1, min(2, rows.count)))
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(rows) { gain in gainTile(gain) }
        }
    }

    /// The symbol of what grows, then "500 > 900".
    private func gainTile(_ gain: Gain) -> some View {
        HStack(spacing: 5) {
            gainIcon(gain.icon)
            Spacer(minLength: 0)
            Text(verbatim: gain.now)
            Image(systemName: "arrowtriangle.right.fill")
                .font(.system(size: 9, weight: .black))
                .foregroundStyle(GameUI.Palette.header)
            Text(verbatim: gain.next).foregroundStyle(Color(red: 0.20, green: 0.50, blue: 0.08))
        }
        .font(GameUI.font(15))
        .foregroundStyle(Art.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, 10)
        .frame(height: 38)
        .background(GameUI.Palette.tile, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(GameUI.Palette.edge.opacity(0.45), lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(gain.label)
        .accessibilityValue(Text("\(gain.now) becomes \(gain.next)"))
    }

    @ViewBuilder
    private func gainIcon(_ icon: GainIcon) -> some View {
        switch icon {
        case .resource(let resource):
            ResourceIcon(resource: resource, size: 24)
        case .ripening:
            HStack(spacing: 2) {
                ResourceIcon(resource: .nectar, size: 22)
                Image(systemName: "chevron.right").font(.system(size: 9, weight: .black))
                ResourceIcon(resource: .honey, size: 22)
            }
        case .symbol(let name):
            Image(systemName: name)
                .font(.system(size: 19, weight: .black))
                .foregroundStyle(GameUI.Palette.header)
        case .structure(let kind):
            StructureIcon(kind: kind).frame(width: 32, height: 32)
        }
    }

    // MARK: Building

    private func upgrade(_ structure: Structure) -> some View {
        let next = structure.level + 1
        let cost = Balance.cost(structure.kind, toLevel: next)
        let block = game.state.upgradeBlock(structure.id)
        return VStack(spacing: 10) {
            if let block { HiveBlockBadge(block: block, kind: structure.kind) }
            HiveBigButton(title: Text("Upgrade"), honey: cost.honey,
                          seconds: fasterTime(structure.kind, toLevel: next, cost.seconds) ?? cost.seconds,
                          isShort: HiveText.isShortOfHoney(block),
                          isOn: block == nil && guide.allows(.upgrade(structure.id))) {
                guard game.upgrade(structure) == nil else { return }
                guide.events.send(.upgradeStarted(structure.id))
            }
            .accessibilityLabel(Text("Upgrade to level \(next)"))
            .accessibilityHint(Text(verbatim: block.map { HiveText.explanation($0, for: structure.kind) } ?? ""))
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
        return VStack(spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "hammer.fill")
                    .font(.system(size: 20, weight: .black))
                    .foregroundStyle(GameUI.Palette.header)
                    .accessibilityHidden(true)
                GameProgressBar(share: done, height: 22)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Build progress"))
                    .accessibilityValue(Text(verbatim: min(max(done, 0), 1).formatted(.percent.precision(.fractionLength(0)))))
                // The game refreshes every second, but the clock ticks even if it doesn't.
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(verbatim: GameTime.short(finish.timeIntervalSinceNow))
                        .font(GameUI.font(17).monospacedDigit())
                        .foregroundStyle(Art.ink)
                        .accessibilityLabel(Text("Time left: \(HiveFormat.timeLeft(until: finish))"))
                }
            }
            if game.state.royalJelly > 0 || guide.finishesForFree {
                Button {
                    game.finishNow(build, free: guide.finishesForFree)
                } label: {
                    HStack(spacing: 10) {
                        Text("Finish now")
                        Spacer(minLength: 0)
                        if guide.finishesForFree {
                            Text("Free")
                        } else {
                            Amount(.royalJelly, 1, isGain: false, size: 21)
                        }
                    }
                }
                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .large, isWide: true))
                .disabled(!guide.allows(.finishNow(structure.id)))
                .accessibilityLabel(guide.finishesForFree ? Text("Finish now (free)") : Text("Finish now (1 royal jelly)"))
                .hiveSpotlight(guide.isSpotlit(.finishNow(structure.id)))
                .hiveFrame(.finishNow(structure.id), inSheet: true)
                .id(HiveControl.finishNow(structure.id))
            }
        }
    }
}
