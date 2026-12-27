import Accessibility
import SpriteKit
import SwiftUI

/// The home screen: the hive's world, with the resource bar floating over it.
struct HiveScreen: View {
    @EnvironmentObject var game: GameStore
    @ObservedObject private var shell = Shell.shared
    /// Holds the scene, what is open and what is being placed.
    @ObservedObject private var guide = HiveGuide.shared
    @ObservedObject private var firstWeek = FirstWeekDirector.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isVisible = false
    @State private var toasts: [HiveToast] = []
    @State private var isGearOpen = false

    private var isDark: Bool { game.isAsleep || colorScheme == .dark }
    /// Whether the hive is really in front of the user.
    private var isInFront: Bool { isVisible && scenePhase == .active && !shell.showInstagram }
    /// Toasts wait until nothing covers the hive.
    private var canShowEvents: Bool { isInFront && shell.hasTurned && !isGearOpen && guide.openSheet == nil && !game.hasNews && !isWinterInFront }
    /// The hive winters, or the welcome back from winter shows.
    private var isWinterInFront: Bool { game.state.isWintering || game.state.winterWakeToShow != nil }

    var body: some View {
        layers
            // At night the hive is dark even in light mode, so text on it must be light.
            .environment(\.colorScheme, isDark ? .dark : .light)
            .animation(.easeInOut(duration: 0.8), value: game.isAsleep)
            .onAppear {
                isVisible = true
                if game.state.introDone { GameCenter.shared.resume() }
            }
            .onChange(of: game.state.streak.best) { _, _ in GameCenter.shared.report(game.state) }
            .onChange(of: game.state.week?.raidsDrivenOff) { _, _ in GameCenter.shared.report(game.state) }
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
            .onChange(of: game.away != nil) { _, showing in
                // So does the welcome back.
                if showing {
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
                .huneeExplains(.build)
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
                .huneeExplains(.colony)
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
            IntroChamberArrow()
            NextActionArrow(canShow: canShowEvents && !guide.isRaidPlaying && !isPlacing && !isGearOpen && guide.allowed == nil && game.state.introDone
                                // A new day of the first week is about to be told.
                                && !firstWeek.isReading && game.state.firstWeekLesson == nil && IntroDirector.shared.mode == .off
                                // A message above the tabs is read first: the arrow would stand on it.
                                && toasts.isEmpty,
                            canBuildNow: canBuildNow)
            if isGearOpen { gearPanel }
        }
        .onChange(of: isGearOpen || !toasts.isEmpty, initial: true) { _, wait in guide.tabArrowsWait = wait }
        .onChange(of: gearMustClose) { _, must in
            if must { isGearOpen = false }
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
        return VStack(alignment: .trailing, spacing: 5) {
            NextGoalCard()
            GameChip {
                Image(systemName: "hammer.fill").foregroundStyle(GameUI.Palette.honey)
                Text(verbatim: "\(state.freeBuilderTeams)/\(state.builderTeams)")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Builder teams: \(state.freeBuilderTeams) of \(state.builderTeams) free"))
            TileButton(title: Text("Build"), color: GameUI.Palette.honey, side: 74, badge: canBuildNow ? state.freeBuilderTeams : 0,
                       action: { guide.openBuildList() }) {
                Image(systemName: "hammer.fill")
                    .font(.system(size: 28, weight: .black))
                    .foregroundStyle(.white)
                    .gameOutline()
            }
            // It breathes while a builder team is free and there is honey for something.
            .modifier(Breathing(isOn: canBuildNow && !reduceMotion && guide.allowed == nil))
            .overlay {
                if guide.isSpotlit(.buildButton) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(.white, lineWidth: 4).padding(.bottom, 5)
                }
            }
            .disabled(!guide.allows(.buildButton))
            .accessibilityLabel(Text("Build"))
            .hiveFrame(.buildButton)
            .hiveFrame(.explore(.build))
        }
        .dynamicTypeSize(.large)
    }

    /// A builder team is free and the honey is there for at least one upgrade or new chamber.
    private var canBuildNow: Bool {
        let state = game.state
        guard state.introDone, state.freeBuilderTeams > 0, !state.isWintering else { return false }
        return state.structures.contains { !$0.kind.isInstant && state.upgradeBlock($0.id) == nil }
            || StructureKind.chambers.contains { state.placeBlock($0) == nil }
    }

    private var buttons: some View {
        VStack(alignment: .leading, spacing: 8) {
            // The meadow map, with the scouts and their dances. Not during the intro.
            // In a row of its own, with the season: four buttons in one row run into the tabs.
            // In a hive's first week each arrives on its day.
            if game.state.introDone {
                HStack(spacing: 8) {
                    if game.state.unlocked(.dance) { MeadowButton().firstWeekSpotlight(.dance).firstWeekSpotlight(.scouts).explores(.meadow) }
                    SeasonButton().firstWeekSpotlight(.season).explores(.season)
                    BasketButton()
                }
            }
            tools
        }
    }

    private var tools: some View {
        HStack(alignment: .bottom, spacing: 8) {
            // The list of chambers and "show the whole hive" live in the gear's menu.
            if guide.shows(.gear) { gearMenu }
            // Friends' leaderboards.
            if game.state.introDone {
                HiveRoundButton(symbol: "trophy.fill", label: Text("Friends")) { GameCenter.shared.open() }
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
        // Nothing to collect is offered during the intro, in winter or while things are moved about.
        var harvests: [HiveSnapshot.Waiting] = []
        if state.introDone, !state.isWintering, !isPlacing {
            for what in Harvest.allCases where state.showsCollect(what) {
                harvests.append(HiveSnapshot.Waiting(what: what, isFull: state.isHoldFull(what), isBlocked: state.storesFull(for: what)))
            }
        }
        // What is still to come shows under the same conditions.
        let showsNext = state.introDone && !state.isWintering && !isPlacing
        let plots = showsNext ? guide.plots(of: state) : []
        return HiveSnapshot(items: items, twigs: twigs, bees: state.bees, trips: state.trips.map(\.id),
                            hasNectar: state.nectar >= 1, foragersWaiting: state.foragersWaiting && !state.isWintering,
                            isAsleep: game.isAsleep,
                            pace: state.vigorMultiplier(at: Date()), reduceMotion: reduceMotion,
                            isWintering: state.isWintering, trades: state.roster().counts, harvests: harvests,
                            plots: plots, canPayPlots: plots.map { state.honey >= $0.honey },
                            hasIdleBuilders: showsNext && !game.isAsleep && state.freeBuilderTeams > 0,
                            waspScouts: showsNext ? waspScouts(of: state) : 0)
    }

    /// One wasp keeps watch from the moment they are sighted, two on the last day, three in the last hours.
    private func waspScouts(of state: GameState) -> Int {
        guard let raid = state.raidComing, state.unlocked(.raids) else { return 0 }
        let left = raid.landsAt.timeIntervalSinceNow
        return left < 3 * 3600 ? 3 : left < 24 * 3600 ? 2 : 1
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
                        ResourceIcon(resource: game.state.trembleCause == .cellsFull ? .nectar : .honey, size: 16)
                        Text("Full")
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(trembleLabel)
            }
        }
        .allowsHitTesting(false)
    }

    private var trembleLabel: Text {
        switch game.state.trembleCause {
        case .honeyFull: return Text("Foragers are trembling: the honey stores are full")
        case .honeyWaiting: return Text("Foragers are trembling: the nectar cells are full of ripe honey to collect")
        default: return Text("Foragers are trembling: the nectar cells are full")
        }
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
        // The bees still fly in, but what the welcome back has told needs no message.
        let untold = Array(events.dropFirst(game.toldEvents))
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

        show(HiveToast.make(from: untold))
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
        HiveRoundButton(symbol: "gearshape.fill", label: Text("Hive menu")) { isGearOpen = true }
            .disabled(!guide.allows(.gear))
            .hiveFrame(.gear)
    }

    /// The menu makes way for anything else that wants the screen.
    private var gearMustClose: Bool {
        !isInFront || isPlacing || guide.openSheet != nil || game.hasNews || isWinterInFront
            || firstWeek.isReading || !guide.allows(.gear) || !guide.shows(.gear)
    }

    private var gearPanel: some View {
        ZStack(alignment: .bottomLeading) {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { isGearOpen = false }
                .accessibilityHidden(true)
            HiveGearPanel(showsColony: game.state.introDone && game.state.unlocked(.colony),
                          isRearranging: guide.isRearranging,
                          collectable: game.state.introDone && !game.state.isWintering
                              ? Harvest.allCases.filter { game.state.waiting($0) >= 1 } : [],
                          onClose: { isGearOpen = false },
                          onReset: { toasts = [] })
                .padding(.leading, 12)
                // Just above the gear, and clear of the tabs.
                .padding(.bottom, 72)
        }
    }
}

/// What the gear button opens. The hive screen redraws every second, so this watches nothing
/// itself and holds only plain buttons.
private struct HiveGearPanel: View {
    /// Whether the colony and the field guide are open to the player yet.
    let showsColony: Bool
    let isRearranging: Bool
    /// What waits on the comb, for those who can't tap the bubbles (VoiceOver can't see into the world).
    let collectable: [Harvest]
    let onClose: () -> Void
    /// Debug builds only: the hive starts over.
    let onReset: () -> Void

    /// Only ever true in debug builds.
    @State private var showsDebug = false

    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)

    var body: some View {
        VStack(spacing: 8) {
            // One or the other: in landscape there is no room for both.
            if !showsDebug { items }
            #if DEBUG
            Button { showsDebug.toggle() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "ladybug.fill")
                    Text(verbatim: "Debug")
                    Image(systemName: showsDebug ? "chevron.down" : "chevron.right")
                }
            }
            .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.gray, size: .small, isWide: true))
            if showsDebug { debugItems }
            #endif
        }
        .gamePanel(padding: 12)
        .frame(width: 360)
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Hive menu"))
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onClose() }
    }

    private var items: some View {
        let guide = HiveGuide.shared
        return LazyVGrid(columns: HiveGearPanel.columns, spacing: 8) {
            if showsColony {
                item(Text("Colony"), "person.3.fill", GameUI.Palette.honey) {
                    FirstWeekDirector.shared.used(.colony)
                    guide.markExplored(.colony)
                    guide.openSheet = .colony
                }
                item(Text("Field guide"), "book.fill", GameUI.Palette.honey) { guide.openSheet = .fieldGuide }
            }
            ForEach(collectable, id: \.self) { what in
                item(what == .honey ? Text("Collect honey") : Text("Collect pollen"), "arrow.down.to.line", GameUI.Palette.honey) {
                    if GameStore.shared.collect(what) < 0.5 {
                        guide.notice = what == .honey ? String(localized: "Honey Stores full") : String(localized: "No room for pollen")
                    }
                }
            }
            // Also the way to every chamber with VoiceOver.
            item(Text("Chambers"), "list.bullet", GameUI.Palette.green) { guide.openSheet = .chambers }
            item(Text("Whole hive"), "scope", GameUI.Palette.green) { guide.scene.showWholeHive() }
            item(Text("Home view"), "house.fill", GameUI.Palette.green) { guide.scene.goHome() }
            item(Text("Settings"), "moon.zzz.fill", GameUI.Palette.blue) { guide.openSheet = .sleep }
            item(Text("Instagram settings"), "paperplane.fill", GameUI.Palette.blue) { guide.openSheet = .instagram }
            if isRearranging {
                item(Text("Stop rearranging"), "checkmark", GameUI.Palette.green) { guide.setRearranging(false) }
            } else {
                item(Text("Rearrange"), "square.grid.3x3.fill", GameUI.Palette.green) { guide.setRearranging(true) }
            }
        }
    }

    /// A button that closes the menu, then does its thing.
    private func item(_ title: Text, _ symbol: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button {
            onClose()
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).accessibilityHidden(true)
                title
            }
        }
        .buttonStyle(ChunkyButtonStyle(color: color, size: .small, isWide: true))
    }

    #if DEBUG
    private var debugItems: some View {
        let game = GameStore.shared
        let guide = HiveGuide.shared
        return ScrollView {
            LazyVGrid(columns: HiveGearPanel.columns, spacing: 8) {
                // In two groups: a view builder takes ten views at most.
                Group {
                    debugItem("Skip 1 hour") { game.debugSkip(hours: 1) }
                    debugItem("Skip 8 hours") { game.debugSkip(hours: 8) }
                    debugItem("Away 4 days") { game.debugAway(days: 4) }
                    debugItem("Away 20 days") { game.debugAway(days: 20) }
                    debugItem("Away 3 hours") { game.debugRewind(seconds: 3 * 3600) }
                    debugItem("Away 3 hours, wasps landed") {
                        game.debugRaid(inSeconds: -60)
                        game.debugRewind(seconds: 3 * 3600)
                    }
                    debugItem("Wasps land in 8 seconds") { game.debugRaid() }
                    debugItem("Wasps land in a day") { game.debugRaid(inSeconds: 100_000) }
                    debugItem("Season +10 petals") { game.debugPetals(10) }
                }
                Group {
                    debugItem("Fill the hive (swarm fever)") { game.debugSwarmFever() }
                    debugItem("Scouts reach a quorum") { game.debugSwarmQuorum() }
                    debugItem("First week: start, or next day") { game.debugFirstWeek() }
                    debugItem("Play wasp raid") {
                        guide.focusOnRaid()
                        guide.playRaid(wasps: 5) {}
                    }
                    debugItem("Reset hive", color: GameUI.Palette.red) {
                        game.debugReset()
                        game.clearEvents()
                        onReset()
                    }
                    debugItem("Arrows: forget what I tried") {
                        guide.debugForgetExplored()
                        HuneeTips.shared.debugForget()
                    }
                }
                Group {
                    debugItem("Basket: one more thing done") { game.debugFillBasket() }
                    debugItem("Wasps land in 20 hours") { game.debugSightRaid() }
                }
            }
        }
        .frame(height: 180)
    }

    private func debugItem(_ title: String, color: Color = GameUI.Palette.honey, action: @escaping () -> Void) -> some View {
        Button {
            onClose()
            action()
        } label: {
            Text(verbatim: title).minimumScaleFactor(0.5)
        }
        .buttonStyle(ChunkyButtonStyle(color: color, size: .small, isWide: true))
    }
    #endif
}

/// A slow swell, for the one button that has something for the player right now.
private struct Breathing: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !isOn)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            content.scaleEffect(isOn ? 1 + 0.045 * (0.5 + 0.5 * sin(t * 3.2)) : 1, anchor: .bottom)
        }
    }
}
