import SwiftUI

/// Which part of the app is in front. Notifications and the Screen Time shield change it.
@MainActor
final class Shell: ObservableObject {
    static let shared = Shell()

    enum Tab: Hashable { case hive, today, journal, instagram }

    @Published var tab: Tab = .hive
    /// Instagram (with Reels blocked) covers the game while this is on.
    @Published var showInstagram = false
}

/// The app's frame: the hive is home, with Today (the checklist) and the Journal
/// beside it. Instagram, with Reels blocked as before, opens over the top and
/// keeps its place while you are back in the hive.
struct AppShell: View {
    @EnvironmentObject private var game: GameStore
    @StateObject private var shell = Shell.shared
    @StateObject private var deepLink = DeepLink.shared
    @StateObject private var intro = IntroDirector.shared
    @Environment(\.scenePhase) private var scenePhase
    /// Instagram isn't loaded until it is first opened.
    @State private var instagramLoaded = false

    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            TabView(selection: tabSelection) {
                HiveScreen()
                    .toolbar(tabBar, for: .tabBar)
                    .waxTabBar()
                    .tabItem { Label("Hive", systemImage: "hexagon.fill") }
                    .tag(Shell.Tab.hive)
                TodayScreen()
                    .toolbar(tabBar, for: .tabBar)
                    .waxTabBar()
                    .tabItem { Label("Today", systemImage: "checklist") }
                    .tag(Shell.Tab.today)
                JournalScreen()
                    .toolbar(tabBar, for: .tabBar)
                    .waxTabBar()
                    .tabItem { Label("Journal", systemImage: "book.closed.fill") }
                    .tag(Shell.Tab.journal)
                Color.clear
                    .tabItem { Label("Instagram", systemImage: "paperplane") }
                    .tag(Shell.Tab.instagram)
            }
            .tint(Art.Resource.honey.color)
            // While the intro dims the hive, VoiceOver stays with the intro.
            .accessibilityHidden(intro.coversHive)

            // The first-run intro. Its arrows are in a window of their own (IntroWindow).
            IntroOverlay()

            if instagramLoaded {
                RootView(isShowing: shell.showInstagram) { shell.showInstagram = false }
                    .opacity(shell.showInstagram ? 1 : 0)
                    .allowsHitTesting(shell.showInstagram)
                    .accessibilityHidden(!shell.showInstagram)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: shell.showInstagram)
        .onChange(of: shell.showInstagram) { _, showing in
            if showing { instagramLoaded = true }
            Orientation.set(forInstagram: showing)
        }
        // A notification or the shield's button asked for a page on Instagram.
        .onChange(of: deepLink.pendingPath) { _, path in
            if path != nil { shell.showInstagram = true }
        }
        .onAppear {
            if deepLink.pendingPath != nil { shell.showInstagram = true }
            Orientation.set(forInstagram: shell.showInstagram)
            Orientation.apply()
            intro.startIfNeeded()
        }
        // Only a debug reset turns this off again.
        .onChange(of: game.state.introDone) { _, done in
            if !done { intro.startIfNeeded() }
        }
        .onReceive(tick) { _ in
            if scenePhase == .active, !shell.showInstagram { game.refresh() }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await game.appBecameActive() }
        }
        .onChange(of: scenePhase) { _, phase in
            // A focus timer without the lock needs Nectar on screen.
            if phase == .background { game.focusScene(active: false) } else if phase == .active { game.focusScene(active: true) }
            if phase != .active { game.save() }
        }
        .sheet(item: $game.report) { report in
            MorningReportView(report: report)
        }
    }

    /// During the intro there is only the hive.
    private var tabBar: Visibility { intro.hidesTabBar ? .hidden : .automatic }

    /// The Instagram tab doesn't switch tabs: it opens Instagram over the game.
    private var tabSelection: Binding<Shell.Tab> {
        Binding(get: { shell.tab }, set: { new in
            if new == .instagram { shell.showInstagram = true } else { shell.tab = new }
        })
    }
}

private extension View {
    /// Dark wax behind the tabs, so the honey tint stands out by day and by night.
    func waxTabBar() -> some View {
        self
            .toolbarBackground(GameUI.Palette.edge, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .toolbarColorScheme(.dark, for: .tabBar)
    }
}

extension MorningReport: Identifiable {
    var id: String { day }
}
