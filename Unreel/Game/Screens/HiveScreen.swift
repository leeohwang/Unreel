import Accessibility
import SpriteKit
import SwiftUI

/// The home screen: the hive's world, with the resource bar floating over it.
struct HiveScreen: View {
    @EnvironmentObject var game: GameStore
    @ObservedObject private var shell = Shell.shared
    /// Holds the scene, what is open and what is being placed.
    @ObservedObject private var guide = HiveGuide.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isVisible = false
    @State private var toasts: [HiveToast] = []

    private var isDark: Bool { game.isAsleep || colorScheme == .dark }
    /// Whether the hive is really in front of the user.
    private var isInFront: Bool { isVisible && scenePhase == .active && !shell.showInstagram }
    /// Toasts wait until nothing covers the hive.
    private var canShowEvents: Bool { isInFront && guide.openSheet == nil && game.report == nil && !isWinterInFront }
    /// The hive winters, or the welcome back from winter shows.
    private var isWinterInFront: Bool { game.state.isWintering || game.state.winterWakeToShow != nil }

    var body: some View {
        layers
            // At night the hive is dark even in light mode, so text on it must be light.
            .environment(\.colorScheme, isDark ? .dark : .light)
            .animation(.easeInOut(duration: 0.8), value: game.isAsleep)
            .onAppear { isVisible = true }
            .onDisappear {
                isVisible = false
                guide.setRearranging(false)
                guide.cancelPlacement(force: true)
            }
            .onChange(of: game.state.structures) { old, new in guide.structuresChanged(from: old, to: new) }
            .onChange(of: guide.notice) { _, text in
                guard let text else { return }
                guide.notice = nil
                show([HiveToast(symbol: "info.circle.fill", text: text)])
            }
            .onChange(of: canShowEvents, initial: true) { _, _ in takeEvents() }
            .onChange(of: game.events) { _, _ in takeEvents() }
            .onChange(of: hasNewSeasonStep, initial: true) { _, _ in showSeasonStep() }
            .onChange(of: game.report?.day) { _, day in
                // The morning report needs the screen to itself.
                if day != nil {
                    guide.openSheet = nil
                    guide.cancelPlacement(force: true)
                }
            }
            .task(id: toasts.first?.id) { await dismissToast() }
            .sheet(item: $guide.openSheet) { sheet in contents(of: sheet) }
    }

    @ViewBuilder
    private func contents(of sheet: HiveSheet) -> some View {
        switch sheet {
        case .structure(let id):
            StructureSheet(structureID: id)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .obstacle(let id):
            ObstacleSheet(obstacleID: id)
                .presentationDetents([.height(300), .medium])
                .presentationDragIndicator(.visible)
        case .buildList:
            BuildList()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .chambers:
            ChambersList()
                .presentationDetents([.medium, .large])
        case .sleep:
            HiveSettingsView()
        case .instagram:
            SettingsView()
        case .colony:
            ColonyScreen()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .fieldGuide:
            FieldGuideScreen()
        }
    }

    private var layers: some View {
        ZStack {
            world
            VStack(spacing: 8) {
                // Banners go between the two corners.
                HiveHUD {
                    FirstWeekChip(canShow: canShowEvents && !isPlacing)
                    WeekOverlay(canShow: canShowEvents && !isPlacing)
                    SwarmOverlay(canShow: canShowEvents && !isPlacing)
                }
                    .overlay(alignment: .top) { if !game.state.isWintering { banners } }
                Spacer(minLength: 0)
                if isPlacing {
                    PlacingBar()
                } else {
                    // Small tools in the left corner, the big Build button in the right.
                    HStack(alignment: .bottom, spacing: 8) {
                        buttons
                        Spacer(minLength: 0)
                        if guide.shows(.buildButton) { buildButton }
                    }
                    // Above the tabs.
                    .overlay(alignment: .bottom) { messages.padding(.bottom, 66) }
                    // None of them work in winter.
                    .opacity(game.state.isWintering ? 0 : 1)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 6)
            if guide.placement != nil { PlacingControls() }
        }
    }

    // MARK: The world

    /// The buttons at the bottom make room while something is being placed.
    private var isPlacing: Bool { guide.placement != nil || guide.isRearranging }

    private var world: some View {
        GeometryReader { proxy in
            SpriteView(scene: guide.scene, isPaused: false, preferredFramesPerSecond: 30)
                .ignoresSafeArea()
                .accessibilityHidden(true)
                .onChange(of: proxy.safeAreaInsets, initial: true) { _, safe in
                    // Roughly what the bars above and below the world cover.
                    // In landscape the badge and bars sit in the top corners and the buttons in the
                    // bottom corners, so the sides are covered, and the tabs at the bottom.
                    // A keyboard (an intro card's) counts as a safe area too, and must not move the hive.
                    guide.scene.setInsets(UIEdgeInsets(top: safe.top + 8, left: safe.leading + 110,
                                                       bottom: min(safe.bottom, 40) + 52, right: safe.trailing + 150))
                }
        }
        .overlay {
            // A SpriteView is gray until its first picture is ready.
            if !guide.hasDrawn {
                Color(uiColor: HiveTextures.meadowInk.ui).ignoresSafeArea().allowsHitTesting(false)
            }
        }
        .onChange(of: snapshot, initial: true) { _, new in
            guide.scene.apply(new)
            guide.dropLostPlacement()
        }
        // A SpriteView that starts paused never draws, so the view always runs
        // and the scene itself is paused while the hive is hidden.
        .onChange(of: isInFront, initial: true) { _, front in guide.scene.isShowing = front }
    }

    /// The builders that are free, over the button that gives them work.
    private var buildButton: some View {
        let state = game.state
        return VStack(spacing: 5) {
            GameChip {
                Image(systemName: "hammer.fill").foregroundStyle(GameUI.Palette.honey)
                Text(verbatim: "\(state.freeBuilderTeams)/\(state.builderTeams)")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Builder teams: \(state.freeBuilderTeams) of \(state.builderTeams) free"))
            TileButton(title: Text("Build"), color: GameUI.Palette.honey, side: 74, action: { guide.openBuildList() }) {
                Image(systemName: "hammer.fill")
                    .font(.system(size: 28, weight: .black))
                    .foregroundStyle(.white)
                    .gameOutline()
            }
            .overlay {
                if guide.isSpotlit(.buildButton) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(.white, lineWidth: 4).padding(.bottom, 5)
                }
            }
            .disabled(!guide.allows(.buildButton))
            .accessibilityLabel(Text("Build"))
            .hiveFrame(.buildButton)
        }
        .dynamicTypeSize(.large)
    }

    private var buttons: some View {
        VStack(alignment: .leading, spacing: 8) {
            // The meadow map, with the scouts and their dances. Not during the intro.
            // In a row of its own, with the season: four buttons in one row run into the tabs.
            // In a hive's first week each arrives on its day.
            if game.state.introDone {
                HStack(spacing: 8) {
                    if game.state.unlocked(.dance) { MeadowButton().firstWeekSpotlight(.dance).firstWeekSpotlight(.scouts) }
                    SeasonButton().firstWeekSpotlight(.season)
                }
            }
            tools
        }
    }

    private var tools: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if guide.shows(.gear) { gearMenu }
            if guide.shows(.chambersButton) {
                // Also the way to every chamber with VoiceOver, which can't see into the world.
                HiveRoundButton(symbol: "list.bullet", label: Text("Chambers")) { guide.openSheet = .chambers }
                    .disabled(!guide.allows(.chambersButton))
                    .hiveFrame(.chambersButton)
            }
            if guide.shows(.recenterButton) {
                HiveRoundButton(symbol: "scope", label: Text("Show the whole hive")) { guide.scene.recenter() }
                    .disabled(!guide.allows(.recenterButton))
                    .hiveFrame(.recenterButton)
                    .accessibilityHidden(true)
            }
        }
    }

    private var snapshot: HiveSnapshot {
        let state = game.state
        // In steps of half a percent, so long builds don't redraw every second.
        func progress(_ left: TimeInterval, of total: TimeInterval) -> Double {
            (min(max(1 - left / max(total, 1), 0), 1) * 200).rounded() / 200
        }
        let items = state.structures.map { structure -> HiveSnapshot.Item in
            var item = HiveSnapshot.Item(id: structure.id, kind: structure.kind, level: structure.level,
                                         at: structure.at, variant: structure.variant ?? 0)
            if let build = state.build(for: structure.id) {
                item.progress = progress(build.remainingWork, of: build.totalWork)
                item.timeLeft = HiveFormat.timeLeft(until: state.projectedFinish(of: build))
            }
            return item
        }
        let clears = state.clears ?? []
        let twigs = (state.obstacles ?? []).map { obstacle -> HiveSnapshot.Twig in
            var twig = HiveSnapshot.Twig(id: obstacle.id, look: obstacle.look, at: obstacle.at)
            if let clearing = clears.first(where: { $0.obstacleID == obstacle.id }) {
                twig.progress = progress(clearing.remainingWork, of: clearing.totalWork)
                // Clearing goes at the same speed as building.
                let work = Build(kind: .wall, toLevel: 1, startedAt: state.clock,
                                 totalWork: clearing.totalWork, remainingWork: clearing.remainingWork)
                twig.timeLeft = HiveFormat.timeLeft(until: state.projectedFinish(of: work))
            }
            return twig
        }
        return HiveSnapshot(items: items, twigs: twigs, bees: state.bees, trips: state.trips.map(\.id),
                            hasNectar: state.nectar >= 1, foragersWaiting: state.foragersWaiting && !state.isWintering,
                            isAsleep: game.isAsleep,
                            pace: state.vigorMultiplier(at: Date()), reduceMotion: reduceMotion,
                            isWintering: state.isWintering)
    }

    // MARK: Banners and toasts

    private var banners: some View {
        VStack(spacing: 6) {
            if game.isAsleep {
                HiveBanner(symbol: "moon.zzz.fill") { Text("Asleep") }
            }
            NightShiftBanner()
            if game.state.foragersWaiting {
                HiveBanner(symbol: "exclamationmark.circle.fill") {
                    HStack(spacing: 4) {
                        // Whichever store is in the way: the honey stores, or the nectar cells.
                        ResourceIcon(resource: game.state.trembleCause == .honeyFull ? .honey : .nectar, size: 16)
                        Text("Full")
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(game.state.trembleCause == .honeyFull
                    ? Text("Foragers are trembling: the honey stores are full")
                    : Text("Foragers are trembling: the nectar cells are full"))
            }
        }
        .allowsHitTesting(false)
    }

    private var messages: some View {
        VStack(spacing: 6) {
            if let toast = toasts.first {
                HiveBanner(symbol: toast.symbol) { Text(toast.text) }
                    .id(toast.id)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .allowsHitTesting(false)
    }

    private func takeEvents() {
        guard canShowEvents, !game.events.isEmpty else { return }
        let events = game.events
        game.clearEvents()

        var loads: [Double] = []
        for event in events {
            switch event {
            case .foragersReturned(_, let nectar): loads.append(nectar)
            case .beesHatched(let count): guide.scene.hatch(count)
            default: break
            }
        }
        if !loads.isEmpty { guide.scene.flyHome(loads: loads) }

        show(HiveToast.make(from: events))
    }

    private var hasNewSeasonStep: Bool { canShowEvents && game.state.unseenSeasonSteps > 0 }

    private func showSeasonStep() {
        guard hasNewSeasonStep, let progress = game.seasonProgress else { return }
        game.markSeasonSeen()
        show([HiveToast.season(progress)])
    }

    private func show(_ new: [HiveToast]) {
        withAnimation { toasts.append(contentsOf: new) }
        for toast in new { AccessibilityNotification.Announcement(toast.spoken ?? toast.text).post() }
    }

    private func dismissToast() async {
        guard !toasts.isEmpty else { return }
        try? await Task.sleep(nanoseconds: 2_800_000_000)
        guard !Task.isCancelled, !toasts.isEmpty else { return }
        withAnimation { _ = toasts.removeFirst() }
    }

    // MARK: Menu

    private var gearMenu: some View {
        Image(systemName: "gearshape.fill")
            .font(.system(size: 19, weight: .heavy))
            .foregroundStyle(GameUI.Palette.edge)
            .frame(width: 46, height: 46)
            .background { ChunkySlab(color: GameUI.Palette.tile, radius: 14, lip: 5) }
            .padding(.bottom, 5)
            .accessibilityHidden(true)
            .overlay {
                HiveGearMenu(introDone: game.state.introDone && game.state.unlocked(.colony),
                             isRearranging: guide.isRearranging,
                             isEnabled: guide.allows(.gear)) { toasts = [] }
            }
            .hiveFrame(.gear)
    }
}

/// The menu of the gear button. The hive screen redraws every second, and each time a SwiftUI
/// `Menu` that is open is rebuilt: it flickers, scrolls back and closes its submenus. So this
/// is a clear UIKit button whose menu is only made anew when what it shows changes.
private struct HiveGearMenu: UIViewRepresentable {
    let introDone: Bool
    let isRearranging: Bool
    let isEnabled: Bool
    /// Debug builds only: the hive starts over.
    let onReset: () -> Void

    final class Coordinator { var shown: [Bool]? }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .custom)
        button.showsMenuAsPrimaryAction = true
        button.accessibilityLabel = String(localized: "Hive menu")
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        if button.isEnabled != isEnabled { button.isEnabled = isEnabled }
        let shows = [introDone, isRearranging]
        guard context.coordinator.shown != shows else { return }
        context.coordinator.shown = shows
        button.menu = menu
    }

    private var menu: UIMenu {
        let guide = HiveGuide.shared
        var items: [UIMenuElement] = []
        if introDone {
            items.append(item(String(localized: "Colony"), "person.3.fill") {
                FirstWeekDirector.shared.used(.colony)
                guide.openSheet = .colony
            })
            items.append(item(String(localized: "Field guide"), "book.fill") { guide.openSheet = .fieldGuide })
        }
        items.append(item(String(localized: "Settings"), "moon.zzz") { guide.openSheet = .sleep })
        items.append(item(String(localized: "Instagram settings"), "paperplane") { guide.openSheet = .instagram })
        items.append(isRearranging
            ? item(String(localized: "Stop rearranging"), "checkmark") { guide.setRearranging(false) }
            : item(String(localized: "Rearrange"), "square.grid.3x3") { guide.setRearranging(true) })
        #if DEBUG
        items.append(debugMenu)
        #endif
        return UIMenu(children: items)
    }

    private func item(_ title: String, _ symbol: String? = nil, attributes: UIMenuElement.Attributes = [],
                      _ action: @escaping () -> Void) -> UIAction {
        UIAction(title: title, image: symbol.flatMap { UIImage(systemName: $0)?.withTintColor(UIColor(GameUI.Palette.honey), renderingMode: .alwaysOriginal) }, attributes: attributes) { _ in action() }
    }

    #if DEBUG
    /// In a menu of its own: in landscape one long menu does not fit.
    private var debugMenu: UIMenu {
        let game = GameStore.shared
        let guide = HiveGuide.shared
        return UIMenu(title: "Debug", children: [
            item("Skip 1 hour") { game.debugSkip(hours: 1) },
            item("Skip 8 hours") { game.debugSkip(hours: 8) },
            item("Away 4 days") { game.debugAway(days: 4) },
            item("Away 20 days") { game.debugAway(days: 20) },
            item("Wasps land in 8 seconds") { game.debugRaid() },
            item("Season +10 petals") { game.debugPetals(10) },
            item("Fill the hive (swarm fever)") { game.debugSwarmFever() },
            item("Scouts reach a quorum") { game.debugSwarmQuorum() },
            item("First week: start, or next day") { game.debugFirstWeek() },
            item("Play wasp raid") {
                guide.focusOnRaid()
                guide.playRaid(wasps: 5) {}
            },
            item("Reset hive", attributes: .destructive) {
                game.debugReset()
                game.clearEvents()
                onReset()
            },
        ])
    }
    #endif
}
