import SwiftUI

/// Which part of the app is in front. Notifications and the Screen Time shield change it.
@MainActor
final class Shell: ObservableObject {
    static let shared = Shell()

    enum Tab: Hashable { case hive, today, journal, instagram }

    @Published var tab: Tab = .hive
    /// Instagram (with Reels blocked) covers the game while this is on.
    @Published var showInstagram = false
    /// The screen has finished turning to landscape. A sheet opened during the turn
    /// (the app starts upright) keeps the upright screen's margins, so news waits for this.
    @Published var hasTurned = false
}

/// The tabs, as a strip of the game's own along the bottom. (The system's bar is pale
/// glass with white words on iOS 26, which can't be read over cream.)
private struct GameTabBar: View {
    static let height: CGFloat = 54
    @Binding var tab: Shell.Tab
    /// Today's tasks still to do, shown as a red count on the Today tab.
    var todayLeft = 0
    /// Whether tabs the player has never opened get their arrows now.
    var showsArrows = false

    var body: some View {
        HStack(spacing: 4) {
            item(.hive, "hexagon.fill", Text("Hive"))
            item(.today, "checklist", Text("Today")).hiveFrame(.todayTab).explores(.today)
                .modifier(TabArrow(feature: .today, canShow: showsArrows))
                .overlay(alignment: .topTrailing) {
                    if todayLeft > 0, tab != .today {
                        CountBadge(count: todayLeft).offset(x: 2, y: -8).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
            item(.journal, "book.closed.fill", Text("Journal")).explores(.journal)
                .modifier(TabArrow(feature: .journal, canShow: showsArrows))
            item(.instagram, "paperplane.fill", Text("Instagram")).explores(.instagram)
                .modifier(TabArrow(feature: .instagram, canShow: showsArrows))
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(GameUI.Palette.edge.opacity(0.88)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 2.5))
        .dynamicTypeSize(.large)
    }

    private func item(_ tag: Shell.Tab, _ symbol: String, _ title: Text) -> some View {
        let isOn = tab == tag
        return Button { tab = tag } label: {
            VStack(spacing: 2) {
                Image(systemName: symbol).font(.system(size: 18, weight: .heavy))
                title.font(GameUI.font(11)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(.white)
            .gameOutline()
            .frame(width: 76, height: GameTabBar.height - 8)
            // A quiet brown: the Build button is the one yellow thing on the hive screen.
            .background { if isOn { ChunkySlab(color: GameUI.Palette.header, radius: 12, lip: 0) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(GameRowStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// The app's frame: the hive is home, with Today (the checklist) and the Journal
/// beside it. Instagram, with Reels blocked as before, opens over the top and
/// keeps its place while you are back in the hive.
struct AppShell: View {
    @EnvironmentObject private var game: GameStore
    @StateObject private var shell = Shell.shared
    @StateObject private var deepLink = DeepLink.shared
    @StateObject private var intro = IntroDirector.shared
    @ObservedObject private var firstWeek = FirstWeekDirector.shared
    @ObservedObject private var guide = HiveGuide.shared
    @ObservedObject private var keyboard = KeyboardWatch.shared
    @ObservedObject private var tips = HuneeTips.shared
    @Environment(\.scenePhase) private var scenePhase
    /// Instagram isn't loaded until it is first opened.
    @State private var instagramLoaded = false

    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            TabView(selection: tabSelection) {
                HiveScreen()
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Shell.Tab.hive)
                TodayScreen()
                    .safeAreaInset(edge: .bottom, spacing: 0) { roomForTabs }
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Shell.Tab.today)
                JournalScreen()
                    .safeAreaInset(edge: .bottom, spacing: 0) { roomForTabs }
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Shell.Tab.journal)
            }
            .tint(Art.Resource.honey.color)
            // While the intro dims the hive, VoiceOver stays with the intro.
            .accessibilityHidden(intro.coversHive || isWinterInFront || welcomeBack != nil || firstWeek.isReading)
            .allowsHitTesting(!isWinterInFront)

            // Under the tabs, so Instagram stays in reach.
            if game.state.isWintering {
                WinterOverlay(isOverHive: shell.tab == .hive, bottomRoom: GameTabBar.height + 16)
            }

            if showsTabs {
                GameTabBar(tab: tabSelection,
                           todayLeft: game.state.introDone ? game.state.tasks(on: game.today).filter { !$0.isDone }.count : 0,
                           showsArrows: showsTabArrows)
                    .padding(.bottom, 6)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .ignoresSafeArea(.keyboard)
                    .accessibilityHidden(intro.coversHive || welcomeBack != nil || firstWeek.isReading)
            }

            if let wake = game.state.winterWakeToShow { WinterWakeCard(wake: wake) }

            // Back after a few hours. On a day's first visit the morning report tells the news instead.
            if let news = welcomeBack {
                WelcomeBackView(news: news)
                    .transition(.opacity)
            }

            // The first-run intro. Its arrows are in a window of their own (IntroWindow).
            IntroOverlay()
            // Hunee's lesson of the day, in a new hive's first week.
            FirstWeekOverlay()
            // Hunee says what a tab is for, the first time it is opened.
            HuneeTipLayer(features: [.today, .journal, .instagram])

            if instagramLoaded {
                RootView(isShowing: shell.showInstagram) { shell.showInstagram = false }
                    .opacity(shell.showInstagram ? 1 : 0)
                    .allowsHitTesting(shell.showInstagram)
                    .accessibilityHidden(!shell.showInstagram)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: shell.showInstagram)
        .animation(.easeOut(duration: 0.2), value: welcomeBack != nil)
        .onChange(of: shell.showInstagram) { _, showing in
            if showing { instagramLoaded = true }
            Orientation.set(forInstagram: showing)
        }
        .onChange(of: shell.tab) { old, new in
            if old == .today { tips.left(.today) } else if old == .journal { tips.left(.journal) }
            if new == .today { tips.opened(.today) } else if new == .journal { tips.opened(.journal) }
        }
        // The morning report and the welcome back take the screen from one of Hunee's boxes.
        .onChange(of: game.hasNews) { _, hasNews in
            if hasNews { tips.close() }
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
            if scenePhase == .active, !shell.showInstagram {
                game.refresh()
                game.openNewsIfWaiting()
                firstWeek.showIfDue()
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await game.appBecameActive() }
        }
        .onChange(of: scenePhase) { _, phase in
            // A focus timer without the lock needs Nectar on screen.
            if phase == .background { game.focusScene(active: false) } else if phase == .active { game.focusScene(active: true) }
            if phase != .active { game.save() }
        }
        .sheet(item: morningReport) { report in
            MorningReportView(report: report)
        }
        .background {
            GeometryReader { proxy in
                let isLandscape = proxy.size.width > proxy.size.height
                Color.clear.task(id: isLandscape) {
                    shell.hasTurned = false
                    guard isLandscape, (try? await Task.sleep(for: .seconds(0.6))) != nil else { return }
                    shell.hasTurned = true
                }
            }
            .ignoresSafeArea()
        }
    }

    /// The hive winters, or has just woken and says so.
    private var isWinterInFront: Bool { game.state.isWintering || game.state.winterWakeToShow != nil }

    /// The morning report waits for the screen to turn and for the welcome back from winter.
    private var morningReport: Binding<MorningReport?> {
        Binding(get: { isWinterInFront || !shell.hasTurned ? nil : game.report }, set: { new in
            // Already closed when the player went to watch the raid. The sheet also goes away while
            // the screen turns: that isn't the player closing it, so it comes back after the turn.
            if new == nil, game.report != nil, shell.hasTurned, !isWinterInFront { game.closeNews() }
        })
    }

    private var welcomeBack: AwayNews? {
        isWinterInFront || !shell.hasTurned || game.report != nil ? nil : game.away
    }

    /// During the intro there is only the hive. The tabs also make way for the keyboard
    /// and for the strip shown while something is being placed.
    private var showsTabs: Bool {
        !intro.hidesTabBar && !keyboard.isUp && !(shell.tab == .hive && (guide.placement != nil || guide.isRearranging))
    }

    /// Arrows over the tabs never opened: once the intro is over, and not while someone is talking.
    private var showsTabArrows: Bool {
        game.state.introDone && intro.mode == .off && !firstWeek.isReading && tips.showing == nil
            && !isWinterInFront && !game.hasNews
            && !(shell.tab == .hive && (guide.tabArrowsWait || guide.isRaidPlaying || game.state.firstWeekLesson != nil))
    }

    /// Keeps the last row of a list above the tabs.
    private var roomForTabs: some View {
        Color.clear.frame(height: showsTabs ? GameTabBar.height + 8 : 0)
    }

    /// The Instagram tab doesn't switch tabs: it opens Instagram over the game.
    private var tabSelection: Binding<Shell.Tab> {
        Binding(get: { shell.tab }, set: { new in
            if new == .instagram {
                // The first time, Hunee says what it is before it opens.
                if !tips.opened(.instagram, then: { shell.showInstagram = true }) { shell.showInstagram = true }
            } else {
                shell.tab = new
            }
        })
    }
}

extension MorningReport: Identifiable {
    var id: String { day }
}
