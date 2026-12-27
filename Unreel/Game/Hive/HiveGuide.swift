import Combine
import SwiftUI
import UIKit

// How a guided intro uses the hive screen
// ---------------------------------------
// Everything goes through `HiveGuide.shared`, on the main actor. It exists before the
// screen does, so it can be set up first.
//
// Pointing at things. Put arrows inside a `HiveOverlay { ... }`, over HiveScreen. Its
// content is made again whenever the camera moves, and points returned by
// `screenPoint(for:)` and frames in `frames` are in its coordinates (the whole screen,
// from the top left):
//
//     HiveOverlay {
//         if let p = guide.screenPoint(for: chamberID) { ArrowView().position(x: p.x, y: p.y - 30) }
//     }
//
// Moving the camera. `focus(on:zoom:)`; zoom 1 is the usual distance, 2 twice as close.
//
// Watching. `isBuildListOpen`, `placement`, `selected` and `openSheet` say what is open.
// `events` says what the player just did or what finished (see `Event`). An event is
// sent after the game's state has changed.
//
// Allowing only one thing. Set `allowed` to the controls that may be used; everything
// else ignores taps, and the allowed items in lists and sheets get a bright outline.
// nil allows everything. Dragging what is being placed always works. Typical steps:
//
//     guide.allowed = [.buildButton]                      // then wait for .buildListOpened
//     guide.allowed = [.buildItem(.guardPost)]            // then .placementStarted
//     guide.allowed = [.confirmPlacement]                 // then .placed, then .buildFinished
//     guide.allowed = [.structure(id), .upgrade(id)]      // then .upgradeStarted
//     guide.allowed = []                                  // only watch, as during a raid
//     guide.allowed = nil                                 // the intro is over
//
// A sheet can always be swiped away, so listen to `openSheet` and allow the way back in.
//
// Hiding. Put pieces in `hidden` until the intro introduces them.
//
// The raid. `playRaid(wasps:completion:)`, about 11 seconds, 2 with Reduce Motion. It changes
// nothing in the game. Call `focus` on the Queen's Chamber first so that it is in view.
//
// The first free "Finish now": set `finishesForFree` while it is offered.

/// The parts of the hive screen a tutorial can allow, one by one.
enum HiveControl: Hashable {
    case buildButton, chambersButton, recenterButton, gear
    /// The season's button. Only for pointing at.
    case seasonButton
    /// Something a new player should try, for the arrow that leads them to it (HiveExplore.swift).
    case explore(ExploreFeature)
    /// Panning and zooming.
    case camera
    /// One line of the build list.
    case buildItem(StructureKind)
    /// The tick and the cross while something is being placed. The cross is also "Done".
    case confirmPlacement, cancelPlacement
    /// Tapping a structure or obstacle in the world.
    case structure(UUID), obstacle(UUID)
    /// The buttons in a structure's sheet.
    case upgrade(UUID), finishNow(UUID), move(UUID), remove(UUID)
    /// The button in an obstacle's sheet.
    case clear(UUID)
    /// The tab with the checklist. Only for pointing at.
    case todayTab
}

/// The parts of the HUD that can be hidden until a tutorial shows them.
enum HiveHUDPiece: Hashable, CaseIterable {
    case resources, buildButton, chambersButton, recenterButton, gear
}

enum HiveSheet: Identifiable, Equatable {
    case structure(UUID), obstacle(UUID), buildList, chambers, sleep, instagram, colony, fieldGuide

    var id: String {
        switch self {
        case .structure(let id): return "structure \(id)"
        case .obstacle(let id): return "obstacle \(id)"
        case .buildList: return "build list"
        case .chambers: return "chambers"
        case .sleep: return "sleep"
        case .instagram: return "instagram"
        case .colony: return "colony"
        case .fieldGuide: return "field guide"
        }
    }
}

/// What changes while the camera moves. Only overlays watch it, so the rest of the
/// screen isn't made again on every frame.
@MainActor
final class HiveTracker: ObservableObject {
    /// Counts up whenever the camera or the thing being placed moves.
    @Published fileprivate(set) var revision = 0
    @Published fileprivate(set) var frames: [HiveControl: CGRect] = [:]
}

/// Runs the hive screen: holds the scene, what is open and what is being placed, and is
/// the one door for a guided intro. The comment at the top of this file says how.
@MainActor
final class HiveGuide: ObservableObject {
    static let shared = HiveGuide()

    enum Event: Equatable {
        case buildListOpened
        /// Something new, or a structure to be moved, is in the player's hand.
        case placementStarted(StructureKind)
        case placementCancelled(StructureKind)
        /// A new structure stands on the comb. Walls and decorations are done at once;
        /// for a chamber the builders have just begun.
        case placed(UUID, StructureKind)
        case moved(UUID)
        case removed(StructureKind)
        case upgradeStarted(UUID)
        /// Builders are done: the first build (level 1) or an upgrade.
        case buildFinished(UUID, StructureKind, level: Int)
        case clearingStarted(UUID)
    }

    let events = PassthroughSubject<Event, Never>()

    // MARK: What is open

    /// The sheet over the hive. Set it to nil to close it.
    @Published var openSheet: HiveSheet? {
        didSet {
            guard openSheet != oldValue else { return }
            scene.highlight(selected)
            if openSheet == .buildList { events.send(.buildListOpened) }
        }
    }
    var isBuildListOpen: Bool { openSheet == .buildList }
    /// The structure whose sheet is open.
    var selected: UUID? {
        if case .structure(let id)? = openSheet { return id }
        return nil
    }
    /// What is being placed or moved, and whether it fits where it is.
    @Published private(set) var placement: HivePlacement?
    /// Tapping any structure picks it up.
    @Published private(set) var isRearranging = false
    /// Something to tell the player, shown as a toast by the screen, which then clears it.
    @Published var notice: String?
    /// The world has been drawn. Until then the screen shows the meadow's color.
    @Published private(set) var hasDrawn = false

    // MARK: What a tutorial may set

    @Published var allowed: Set<HiveControl>? {
        didSet { scene.allowsCamera = allows(.camera) }
    }
    @Published var hidden: Set<HiveHUDPiece> = []
    /// "Finish now" costs nothing and is offered even without royal jelly.
    @Published var finishesForFree = false

    func allows(_ control: HiveControl) -> Bool { allowed?.contains(control) ?? true }
    /// Whether a tutorial is pointing at this control.
    func isSpotlit(_ control: HiveControl) -> Bool { allowed?.contains(control) ?? false }
    func shows(_ piece: HiveHUDPiece) -> Bool { !hidden.contains(piece) }

    /// Where the buttons over the hive are, in the coordinates of `HiveOverlay`: the build,
    /// chambers, recenter and gear buttons, and the tick and cross while they show.
    var frames: [HiveControl: CGRect] { tracker.frames }

    // MARK: The scene

    let scene = HiveScene(size: CGSize(width: 390, height: 700))
    let tracker = HiveTracker()

    private init() {
        scene.onTap = { [weak self] target in self?.tapped(target) }
        scene.onPickUp = { [weak self] id in self?.startMoving(id) }
        scene.onCollect = { [weak self] what, id in self?.collect(what, from: id) }
        scene.onPlot = { [weak self] plot in self?.tapped(plot) }
        scene.onPlacement = { [weak self] placement in self?.placementChanged(placement) }
        scene.onFirstFrame = { [weak self] in self?.hasDrawn = true }
        scene.onViewChange = { [weak self] in self?.tracker.revision += 1 }
    }

    /// The top of a structure's picture on the screen, or nil if there is no such structure.
    func screenPoint(for structureID: UUID) -> CGPoint? { scene.top(of: structureID).map { scene.viewPoint($0) } }

    /// The middle of a cell on the screen.
    func screenPoint(for hex: Hex) -> CGPoint? {
        guard scene.size.width > 1 else { return nil }
        return scene.viewPoint(HiveLayout.point(hex))
    }

    /// The top of the thing being placed.
    var placementPoint: CGPoint? { scene.ghostTop.map { scene.viewPoint($0) } }

    /// Moves the camera to a cell. `zoom` 1 is the usual distance, 2 is twice as close, nil keeps it.
    func focus(on hex: Hex, zoom: CGFloat? = nil) { scene.focus(on: HiveLayout.point(hex), zoom: zoom) }

    /// Moves the camera to where a raid is fought.
    func focusOnRaid() { scene.focusOnRaid() }

    func playRaid(wasps: Int, completion: @escaping () -> Void) {
        isRaidPlaying = true
        scene.playRaid(wasps: wasps) { [weak self] in
            self?.isRaidPlaying = false
            completion()
        }
    }

    /// Wasps are over the hive. No arrow points at anything meanwhile.
    @Published private(set) var isRaidPlaying = false

    /// The screen reports every change of the structures here, to find finished builds.
    func structuresChanged(from old: [Structure], to new: [Structure]) {
        guard old != new else { return }
        let before = Dictionary(old.map { ($0.id, $0.level) }, uniquingKeysWith: { first, _ in first })
        for structure in new {
            guard let level = before[structure.id], structure.level > level else { continue }
            events.send(.buildFinished(structure.id, structure.kind, level: structure.level))
        }
    }

    // MARK: Taps

    private func tapped(_ target: HiveTarget) {
        guard openSheet == nil, placement == nil else { return }
        switch target {
        case .structure(let id):
            if allows(.structure(id)) { openSheet = .structure(id) }
        case .obstacle(let id):
            if allows(.obstacle(id)) { openSheet = .obstacle(id) }
        }
    }

    /// An empty plot: straight to placing its chamber there, or a word on what is missing.
    private func tapped(_ plot: OpenPlot) {
        guard openSheet == nil, placement == nil, allowed == nil else { return }
        startPlacing(plot.kind, at: plot.at)
    }

    /// The empty plots, worked out again only when something on the comb has changed: the
    /// hive screen asks many times a second.
    func plots(of state: GameState) -> [OpenPlot] {
        if let known = knownPlots, known.structures == state.structures, known.obstacles == state.obstacles { return known.plots }
        let plots = state.openPlots
        knownPlots = (state.structures, state.obstacles, plots)
        return plots
    }
    private var knownPlots: (structures: [Structure], obstacles: [Obstacle]?, plots: [OpenPlot])?

    // MARK: Collecting

    private let collectFeedback = UIImpactFeedbackGenerator(style: .medium)
    /// Counts up with every collection of a thing, so its bar can pulse.
    @Published private(set) var collections: [Harvest: Int] = [:]
    /// Set once the player has collected anything at all: the arrow that teaches it goes away.
    @Published private(set) var hasCollected = UserDefaults.standard.bool(forKey: HiveGuide.collectedKey)
    private static let collectedKey = "nectar.hasCollected"

    /// The player tapped a chamber with something to collect, or its bubble.
    private func collect(_ what: Harvest, from id: UUID) {
        guard openSheet == nil, placement == nil, allowed == nil else { return }
        let game = GameStore.shared
        let moved = game.collect(what)
        guard moved >= 0.5 else {
            if game.state.waiting(what) >= 1 {
                scene.refuse(id)
                notice = what == .honey ? String(localized: "Honey Stores full") : String(localized: "No room for pollen")
            }
            return
        }
        collectFeedback.impactOccurred()
        scene.collected(what, amount: moved, from: id)
        collections[what, default: 0] += 1
        markExplored(.collect)
        if !hasCollected {
            hasCollected = true
            UserDefaults.standard.set(true, forKey: HiveGuide.collectedKey)
        }
    }

    // MARK: Exploring

    /// The features the player has tried at least once. Their arrows never come back.
    @Published private(set) var explored: Set<String> = Set(UserDefaults.standard.stringArray(forKey: HiveGuide.exploredKey) ?? [])
    /// On how many visits each feature's arrow has shown. After a few it gives up.
    private var exploreVisits: [String: Int] = (UserDefaults.standard.dictionary(forKey: HiveGuide.exploreVisitsKey) as? [String: Int]) ?? [:]
    /// The features whose arrow has shown since the app started.
    private var exploreShownNow: Set<ExploreFeature> = []
    private static let exploredKey = "nectar.explored"
    private static let exploreVisitsKey = "nectar.exploreVisits"
    static let exploreVisitLimit = 4

    func hasExplored(_ feature: ExploreFeature) -> Bool { explored.contains(feature.rawValue) }

    /// The player used the feature: its arrow is gone for good.
    func markExplored(_ feature: ExploreFeature) {
        restArrow()
        guard !explored.contains(feature.rawValue) else { return }
        explored.insert(feature.rawValue)
        UserDefaults.standard.set(Array(explored), forKey: HiveGuide.exploredKey)
    }

    /// The gear's menu or a message is where the tabs' arrows would stand, so they wait. Set by the hive screen.
    @Published var tabArrowsWait = false

    /// Just after a feature was tapped no arrow shows.
    @Published private(set) var arrowRests = false
    private var rest = 0

    /// The next arrow waits until the screen that a tap opens has come up, or it would flash beside it.
    func restArrow() {
        arrowRests = true
        rest += 1
        let mine = rest
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 700_000_000)
            if let self, self.rest == mine { self.arrowRests = false }
        }
    }

    /// Whether the arrow may still point at `feature`: not tried yet, and not ignored on too many visits.
    func mayPoint(at feature: ExploreFeature) -> Bool {
        !hasExplored(feature) && (exploreShownNow.contains(feature) || exploreVisits[feature.rawValue, default: 0] < HiveGuide.exploreVisitLimit)
    }

    /// The arrow is showing at `feature`. Counted once per run of the app.
    func arrowShown(at feature: ExploreFeature) {
        guard exploreShownNow.insert(feature).inserted else { return }
        exploreVisits[feature.rawValue, default: 0] += 1
        UserDefaults.standard.set(exploreVisits, forKey: HiveGuide.exploreVisitsKey)
    }

    #if DEBUG
    /// Debug builds only: every arrow may show again, as for a new player.
    func debugForgetExplored() {
        explored = []
        exploreVisits = [:]
        exploreShownNow = []
        hasCollected = false
        for key in [HiveGuide.exploredKey, HiveGuide.exploreVisitsKey, HiveGuide.collectedKey] { UserDefaults.standard.removeObject(forKey: key) }
    }
    #endif

    /// Season rewards the player has already been pointed at (they opened the season screen).
    @Published private(set) var seasonClaimsSeen = UserDefaults.standard.integer(forKey: HiveGuide.seasonSeenKey)
    private static let seasonSeenKey = "nectar.seasonClaimsSeen"

    /// The season screen was opened with this many rewards to claim.
    func sawSeason(claims: Int) { setSeasonSeen(claims) }
    /// Claimed rewards no longer count as seen, so the next new one gets its arrow.
    func seasonClaimsChanged(to count: Int) { if count < seasonClaimsSeen { setSeasonSeen(count) } }

    private func setSeasonSeen(_ count: Int) {
        guard count != seasonClaimsSeen else { return }
        seasonClaimsSeen = count
        UserDefaults.standard.set(count, forKey: HiveGuide.seasonSeenKey)
    }

    /// The top of the bubble for `what` on the screen, if one shows.
    func bubblePoint(for what: Harvest) -> CGPoint? { scene.bubbleTop(of: what).map { scene.viewPoint($0) } }

    func openBuildList() {
        guard allows(.buildButton) else { return }
        cancelPlacement(force: true)
        setRearranging(false)
        if GameStore.shared.state.introDone { markExplored(.build) }
        openSheet = .buildList
    }

    // MARK: Placing

    private let feedback = UISelectionFeedbackGenerator()
    /// The spot before the last one, so a row of walls goes on in the same direction.
    private var lastPlaced: Hex?

    /// Puts a new structure in the player's hand over a free spot. The honey is spent only
    /// when it is set down. False, with a notice, if there is no room or it can't be built.
    @discardableResult
    func startPlacing(_ kind: StructureKind, variant: Int = 0, at hex: Hex? = nil) -> Bool {
        let state = GameStore.shared.state
        if let block = state.placeBlock(kind) {
            notice = HiveText.reason(block, for: kind)
            return false
        }
        // The plot shown for it, if there is one, so it lands where the player saw it.
        let plot = state.introDone ? plots(of: state).first { $0.kind == kind }?.at : nil
        guard let spot = hex ?? plot ?? state.suggestedSpot(for: kind) else {
            notice = String(localized: "No room left")
            return false
        }
        cancelPlacement(force: true)
        scene.staysWhenSheetCloses()
        openSheet = nil
        lastPlaced = nil
        begin(HivePlacement(kind: kind, variant: kind == .decoration ? variant : 0, at: spot), level: 1)
        return true
    }

    /// Picks up a structure that already stands.
    func startMoving(_ id: UUID) {
        guard allows(.move(id)), placement == nil, let structure = GameStore.shared.state.structure(id) else { return }
        scene.staysWhenSheetCloses()
        openSheet = nil
        begin(HivePlacement(kind: structure.kind, variant: structure.variant ?? 0, moving: id, at: structure.at),
              level: structure.level)
    }

    private func begin(_ new: HivePlacement, level: Int) {
        scene.beginPlacing(new, level: level)
        if new.moving == nil {
            // Close enough to see the cells, but never further out than the player already is.
            let near = scene.homeScale / max(scene.eye.xScale, 0.01)
            scene.focus(on: HiveLayout.point(new.kind, at: new.at), zoom: max(near, 1.25))
        }
        feedback.prepare()
        events.send(.placementStarted(new.kind))
    }

    private func placementChanged(_ new: HivePlacement) {
        if let old = placement, old.at != new.at { feedback.selectionChanged() }
        placement = new
    }

    /// Moves the thing being placed to the spot the game suggests.
    func moveToSuggestedSpot() {
        guard let placement, let spot = GameStore.shared.state.suggestedSpot(for: placement.kind) else { return }
        scene.moveGhost(to: spot)
        scene.focus(on: HiveLayout.point(placement.kind, at: spot), zoom: nil)
    }

    /// Sets a new structure down at the suggested spot in one go, for those who can't drag.
    func placeAtSuggestedSpot(_ kind: StructureKind, variant: Int = 0) {
        guard allows(.buildItem(kind)), startPlacing(kind, variant: variant) else { return }
        confirmPlacement(force: true)
        endPlacing()
    }

    /// The tick.
    func confirmPlacement(force: Bool = false) {
        guard let placement, placement.fits, force || allows(.confirmPlacement) else { return }
        let game = GameStore.shared
        if let id = placement.moving {
            guard let structure = game.state.structure(id), game.move(structure, to: placement.at) else { return }
            endPlacing(at: placement.at)
            events.send(.moved(id))
            return
        }

        let known = Set(game.state.structures.map(\.id))
        if let block = game.place(placement.kind, at: placement.at, variant: placement.kind == .decoration ? placement.variant : nil) {
            notice = HiveText.reason(block, for: placement.kind)
            if block != .doesNotFit { endPlacing() }
            return
        }
        let id = game.state.structures.first { !known.contains($0.id) }?.id
        if placement.kind.isInstant, game.state.placeBlock(placement.kind) == nil, let next = nextSpot(after: placement) {
            // Ready for the next one.
            lastPlaced = placement.at
            scene.moveGhost(to: next)
        } else {
            if placement.kind.isInstant, let block = game.state.placeBlock(placement.kind) {
                notice = HiveText.reason(block, for: placement.kind)
            }
            endPlacing()
        }
        if let id { events.send(.placed(id, placement.kind)) }
    }

    /// Where the next wall piece or flower goes: on in the same direction, or next to the last one.
    private func nextSpot(after placement: HivePlacement) -> Hex? {
        let state = GameStore.shared.state
        var tries: [Hex] = []
        if let last = lastPlaced, last.distance(to: placement.at) == 1 {
            tries.append(Hex(placement.at.q * 2 - last.q, placement.at.r * 2 - last.r))
        }
        tries += Hex.neighbors.map { placement.at + $0 }
        return tries.first { state.fits(placement.kind, at: $0) } ?? state.suggestedSpot(for: placement.kind)
    }

    /// The cross, or "Done". Nothing is spent and a moved structure stays where it was.
    func cancelPlacement(force: Bool = false) {
        guard let placement, force || allows(.cancelPlacement) else { return }
        endPlacing()
        events.send(.placementCancelled(placement.kind))
    }

    private func endPlacing(at spot: Hex? = nil) {
        scene.endPlacing(at: spot)
        placement = nil
        lastPlaced = nil
        tracker.frames[.confirmPlacement] = nil
        tracker.frames[.cancelPlacement] = nil
    }

    func setRearranging(_ on: Bool) {
        guard on != isRearranging else { return }
        if on { openSheet = nil } else { cancelPlacement(force: true) }
        isRearranging = on
        scene.isRearranging = on
    }

    /// Call after the scene got a new snapshot: what was being moved may be gone.
    func dropLostPlacement() {
        if placement != nil, scene.placement == nil { endPlacing() }
    }
}

// MARK: - Overlays

/// Holds things that float over the hive at places in its world, such as a tutorial's
/// arrows. The content is made again whenever the camera moves; `position(_:)` in it is
/// in the coordinates of `HiveGuide.screenPoint(for:)` and `HiveGuide.frames`.
struct HiveOverlay<Content: View>: View {
    @ObservedObject private var guide = HiveGuide.shared
    @ObservedObject private var tracker = HiveGuide.shared.tracker
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) { self.content = content }

    var body: some View {
        // Reading the count is what makes the content follow the camera.
        let _ = tracker.revision
        GeometryReader { _ in
            ZStack(alignment: .topLeading) { content() }
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Tells the guide where a control is, so that a tutorial can point at it.
    /// Things in a sheet are forgotten when they go away, so an arrow never points at an old place.
    func hiveFrame(_ control: HiveControl, inSheet: Bool = false) -> some View {
        background(GeometryReader { proxy in
            Color.clear.onChange(of: proxy.frame(in: .global), initial: true) { _, frame in
                let tracker = HiveGuide.shared.tracker
                if tracker.frames[control] != frame { tracker.frames[control] = frame }
            }
            .onDisappear { if inSheet { HiveGuide.shared.tracker.frames[control] = nil } }
        })
    }

    /// A bright outline while a tutorial wants this control to be used.
    func hiveSpotlight(_ isOn: Bool, cornerRadius: CGFloat = 16) -> some View {
        overlay {
            if isOn {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(Art.Resource.honey.color, lineWidth: 3)
                    .allowsHitTesting(false)
            }
        }
    }
}
