import Accessibility
import SpriteKit
import SwiftUI

/// Keeps one scene alive for as long as the screen exists.
@MainActor
final class HiveSceneHost: ObservableObject {
    let scene = HiveScene(size: CGSize(width: 390, height: 500))
}

/// The home screen: the hive itself, with the resource bar above it.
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
        case structure(StructureKind), sleep, instagram

        var id: String {
            switch self {
            case .structure(let kind): return kind.rawValue
            case .sleep: return "sleep"
            case .instagram: return "instagram"
            }
        }
    }

    private static let nightSky = Color(red: 0.07, green: 0.08, blue: 0.16)

    private var isDark: Bool { game.isAsleep || colorScheme == .dark }
    /// Whether the hive is really in front of the user.
    private var isInFront: Bool { isVisible && scenePhase == .active && !shell.showInstagram }
    /// Toasts wait until nothing covers the hive.
    private var canShowEvents: Bool { isInFront && sheet == nil && game.report == nil }

    var body: some View {
        VStack(spacing: 6) {
            HiveHUD { gearMenu }
                .padding(.horizontal, 12)
                .padding(.top, 4)
            hive
        }
        .background { backdrop.ignoresSafeArea() }
        // At night the hive is dark even in light mode, so text on it must be light.
        .environment(\.colorScheme, isDark ? .dark : .light)
        .animation(.easeInOut(duration: 0.8), value: game.isAsleep)
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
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
            case .sleep:
                HiveSettingsView()
            case .instagram:
                SettingsView()
            }
        }
    }

    // MARK: Hive

    private var hive: some View {
        GeometryReader { proxy in
            let metrics = HiveMetrics(size: proxy.size)
            ZStack {
                SpriteView(scene: host.scene, isPaused: false, preferredFramesPerSecond: 30,
                           options: [.allowsTransparency])
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                ForEach(StructureKind.allCases, id: \.self) { kind in
                    cellButton(kind, metrics: metrics)
                        .position(metrics.point(HiveLayout.slot(kind)))
                }
            }
            .onChange(of: proxy.size, initial: true) { _, size in host.scene.layOut(size: size) }
            .onChange(of: snapshot, initial: true) { _, new in host.scene.apply(new) }
            // A SpriteView that starts paused never draws, so the view always runs
            // and the scene itself is paused while the hive is hidden.
            .onChange(of: isInFront, initial: true) { _, front in host.scene.isShowing = front }
        }
        .overlay(alignment: .top) { banners }
        .overlay(alignment: .bottom) { messages }
    }

    private func cellButton(_ kind: StructureKind, metrics: HiveMetrics) -> some View {
        let level = game.state.level(kind)
        let build = game.state.builds.first { $0.kind == kind }
        let size = metrics.cellSize
        let textSize = max(9, metrics.radius * 0.165)
        return Button {
            sheet = .structure(kind)
        } label: {
            VStack(spacing: 0) {
                Text(kind.name)
                    .font(.system(size: textSize, weight: .semibold, design: .rounded))
                if let build {
                    Text(HiveFormat.timeLeft(until: game.state.projectedFinish(of: build)))
                        .font(.system(size: textSize, weight: .medium, design: .rounded).monospacedDigit())
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(level > 0 && !game.isAsleep ? Art.ink : Color.primary)
            .frame(width: metrics.radius * 1.2)
            .offset(y: metrics.radius * 0.47)
            .frame(width: size.width, height: size.height)
            .contentShape(HexShape())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(kind.name))
        .accessibilityValue(cellStatus(level: level, build: build))
        .accessibilityHint(Text("Shows details and upgrades."))
    }

    private func cellStatus(level: Int, build: Build?) -> Text {
        if let build { return Text("Builders are working on level \(build.toLevel).") }
        return level == 0 ? Text("Not built yet.") : Text("Level \(level)")
    }

    private var snapshot: HiveSnapshot {
        let state = game.state
        var cells: [StructureKind: HiveSnapshot.Cell] = [:]
        for kind in StructureKind.allCases {
            var progress: Double?
            if let build = state.builds.first(where: { $0.kind == kind }) {
                let done = 1 - build.remainingWork / max(build.totalWork, 1)
                // In steps of half a percent, so long builds don't redraw every second.
                progress = (min(max(done, 0), 1) * 200).rounded() / 200
            }
            cells[kind] = HiveSnapshot.Cell(level: state.level(kind), progress: progress)
        }
        return HiveSnapshot(cells: cells, bees: state.bees, trips: state.trips.map(\.id),
                            foragersWaiting: state.foragersWaiting, isAsleep: game.isAsleep,
                            isDark: isDark, reduceMotion: reduceMotion)
    }

    @ViewBuilder
    private var backdrop: some View {
        ZStack {
            if game.isAsleep {
                HiveScreen.nightSky
            } else {
                colorScheme == .dark ? Art.combDark : Art.comb
            }
            if Art.hasImage(Art.hiveBackgroundImageName) {
                // The clear color sets the size, so a large image can't stretch the screen.
                Color.clear
                    .overlay { Image(Art.hiveBackgroundImageName).resizable().scaledToFill() }
                    .clipped()
                    .opacity(game.isAsleep ? 0.3 : 1)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Banners, toasts and the first hint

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
        }
        .padding(.horizontal, 12)
        .allowsHitTesting(false)
    }

    private var messages: some View {
        VStack(spacing: 6) {
            if let toast = toasts.first {
                HiveBanner(symbol: toast.symbol) { Text(toast.text) }
                    .id(toast.id)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if needsFirstBuild {
                HiveBanner(symbol: "hand.tap.fill") { Text("Tap an empty cell to build your first chamber") }
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .allowsHitTesting(false)
    }

    private var needsFirstBuild: Bool {
        game.state.level(.broodNursery) == 0 && game.state.level(.ripeningGallery) == 0 && game.state.builds.isEmpty
    }

    private func takeEvents() {
        guard canShowEvents, !game.events.isEmpty else { return }
        let events = game.events
        game.clearEvents()

        let groups = events.filter { if case .foragersReturned = $0 { return true } else { return false } }.count
        host.scene.flyHome(groups: groups)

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
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text("Hive menu"))
    }
}
