import Accessibility
import SpriteKit
import SwiftUI

/// Keeps one scene alive for as long as the screen exists.
@MainActor
final class HiveSceneHost: ObservableObject {
    let scene = HiveScene(size: CGSize(width: 390, height: 700))
    /// The structure that was just tapped in the scene, until its sheet opens.
    @Published var tapped: StructureKind?

    init() {
        scene.onTap = { [weak self] kind in self?.tapped = kind }
    }
}

/// The home screen: the hive's world, with the resource bar floating over it.
struct HiveScreen: View {
    @EnvironmentObject var game: GameStore
    @ObservedObject private var shell = Shell.shared
    @StateObject private var host = HiveSceneHost()
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isVisible = false
    @State private var sheet: HiveSheet?
    @State private var toasts: [HiveToast] = []

    private enum HiveSheet: Identifiable {
        case structure(StructureKind), chambers, sleep, instagram

        var id: String {
            switch self {
            case .structure(let kind): return kind.rawValue
            case .chambers: return "chambers"
            case .sleep: return "sleep"
            case .instagram: return "instagram"
            }
        }
    }

    private var isDark: Bool { game.isAsleep || colorScheme == .dark }
    /// Whether the hive is really in front of the user.
    private var isInFront: Bool { isVisible && scenePhase == .active && !shell.showInstagram }
    /// Toasts wait until nothing covers the hive.
    private var canShowEvents: Bool { isInFront && sheet == nil && game.report == nil }

    var body: some View {
        ZStack {
            world
            VStack(spacing: 8) {
                HiveHUD { gearMenu }
                banners
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: 8) {
                    messages
                        .frame(maxWidth: .infinity)
                    buttons
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 10)
        }
        // The world runs under the tab bar, which needs its own backing to stay readable.
        .toolbarBackground(.visible, for: .tabBar)
        // At night the hive is dark even in light mode, so text on it must be light.
        .environment(\.colorScheme, isDark ? .dark : .light)
        .animation(.easeInOut(duration: 0.8), value: game.isAsleep)
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .onChange(of: host.tapped) { _, kind in
            guard let kind else { return }
            host.tapped = nil
            if sheet == nil { sheet = .structure(kind) }
        }
        .onChange(of: openStructure) { _, kind in host.scene.highlight(kind) }
        .onChange(of: canShowEvents, initial: true) { _, _ in takeEvents() }
        .onChange(of: game.events) { _, _ in takeEvents() }
        .onChange(of: game.report?.day) { _, day in
            // The morning report needs the screen to itself.
            if day != nil { sheet = nil }
        }
        .task(id: toasts.first?.id) { await dismissToast() }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .structure(let kind):
                StructureSheet(kind: kind)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            case .chambers:
                ChambersList()
                    .presentationDetents([.medium, .large])
            case .sleep:
                HiveSettingsView()
            case .instagram:
                SettingsView()
            }
        }
    }

    // MARK: The world

    private var openStructure: StructureKind? {
        if case .structure(let kind)? = sheet { return kind }
        return nil
    }

    private var world: some View {
        GeometryReader { proxy in
            SpriteView(scene: host.scene, isPaused: false, preferredFramesPerSecond: 30)
                .ignoresSafeArea()
                .accessibilityHidden(true)
                .onChange(of: proxy.safeAreaInsets, initial: true) { _, safe in
                    // Roughly what the bars above and below the world cover.
                    host.scene.setInsets(UIEdgeInsets(top: safe.top + 122, left: 0, bottom: safe.bottom + 30, right: 0))
                }
        }
        .onChange(of: snapshot, initial: true) { _, new in host.scene.apply(new) }
        // A SpriteView that starts paused never draws, so the view always runs
        // and the scene itself is paused while the hive is hidden.
        .onChange(of: isInFront, initial: true) { _, front in host.scene.isShowing = front }
    }

    private var buttons: some View {
        VStack(spacing: 8) {
            // Also the way to every chamber with VoiceOver, which can't see into the world.
            HiveRoundButton(symbol: "list.bullet", label: Text("Chambers")) { sheet = .chambers }
            HiveRoundButton(symbol: "scope", label: Text("Show the whole hive")) { host.scene.recenter() }
                .accessibilityHidden(true)
        }
    }

    private var snapshot: HiveSnapshot {
        let state = game.state
        var cells: [StructureKind: HiveSnapshot.Cell] = [:]
        for kind in StructureKind.allCases {
            var progress: Double?
            var timeLeft = ""
            if let build = state.builds.first(where: { $0.kind == kind }) {
                let done = 1 - build.remainingWork / max(build.totalWork, 1)
                // In steps of half a percent, so long builds don't redraw every second.
                progress = (min(max(done, 0), 1) * 200).rounded() / 200
                timeLeft = HiveFormat.timeLeft(until: state.projectedFinish(of: build))
            }
            cells[kind] = HiveSnapshot.Cell(level: state.level(kind), progress: progress, timeLeft: timeLeft)
        }
        return HiveSnapshot(cells: cells, bees: state.bees, trips: state.trips.map(\.id),
                            hasNectar: state.nectar >= 1, foragersWaiting: state.foragersWaiting,
                            isAsleep: game.isAsleep,
                            pace: state.vigorMultiplier(at: Date()), reduceMotion: reduceMotion)
    }

    // MARK: Banners, the first hint and toasts

    private var banners: some View {
        VStack(spacing: 6) {
            if game.isAsleep {
                HiveBanner(symbol: "moon.zzz.fill") { Text("The hive is asleep") }
            }
            if game.state.foragersWaiting {
                HiveBanner(symbol: "exclamationmark.circle.fill") {
                    Text("Foragers are waiting: the nectar cells are full")
                }
            }
            // Up here it covers only empty ground; lower down it would hide the gate.
            if needsFirstBuild {
                HiveBanner(symbol: "hand.tap.fill") { Text("Tap an empty plot to build your first chamber") }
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

    private var needsFirstBuild: Bool {
        game.state.level(.broodNursery) == 0 && game.state.level(.ripeningGallery) == 0 && game.state.builds.isEmpty
    }

    private func takeEvents() {
        guard canShowEvents, !game.events.isEmpty else { return }
        let events = game.events
        game.clearEvents()

        var loads: [Double] = []
        for event in events {
            switch event {
            case .foragersReturned(_, let nectar): loads.append(nectar)
            case .beesHatched(let count): host.scene.hatch(count)
            default: break
            }
        }
        if !loads.isEmpty { host.scene.flyHome(loads: loads) }

        let new = HiveToast.make(from: events)
        withAnimation { toasts.append(contentsOf: new) }
        for toast in new { AccessibilityNotification.Announcement(toast.text).post() }
    }

    private func dismissToast() async {
        guard !toasts.isEmpty else { return }
        try? await Task.sleep(nanoseconds: 2_800_000_000)
        guard !Task.isCancelled, !toasts.isEmpty else { return }
        withAnimation { _ = toasts.removeFirst() }
    }

    // MARK: Menu

    private var gearMenu: some View {
        Menu {
            Button { sheet = .sleep } label: { Label("Sleep and notifications", systemImage: "moon.zzz") }
            Button { sheet = .instagram } label: { Label("Instagram settings", systemImage: "paperplane") }
            #if DEBUG
            Divider()
            Button("Skip 1 hour") { game.debugSkip(hours: 1) }
            Button("Skip 8 hours") { game.debugSkip(hours: 8) }
            Button("Reset hive", role: .destructive) {
                game.debugReset()
                game.clearEvents()
                toasts = []
            }
            #endif
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 18))
                .foregroundStyle(Color.primary)
                .frame(width: 40, height: 40)
                .background(.regularMaterial, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text("Hive menu"))
    }
}
