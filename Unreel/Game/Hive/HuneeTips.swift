import SwiftUI
import UIKit

// Hunee says what a tab or a section is for, the first time the player opens it.
//
// The explore arrows (HiveExplore.swift) lead a new player to a button; this is what
// meets them behind it: Hunee in the corner with one bubble, gone at a tap and never
// shown for that place again. The sections Hunee already introduced on the hive during
// the first week (the meadow, the colony, the goal, the season) count as explained.
//
// Other screens can watch `HuneeTips.shared.showing` to keep their own news out of the
// way, and should not open anything over the game while it is set.

/// Every word Hunee says about a place. Change the wording here.
enum HuneeTipScript {
    static func text(_ feature: ExploreFeature) -> String? {
        switch feature {
        case .collect: return nil
        case .today: return "This is today's list. Tick a task off and a forager flies home with nectar!"
        case .journal: return "A few lines each evening earn nectar, and this is where you plan tomorrow."
        case .instagram: return "Instagram, with the Reels left out. Every hour the real app stays locked, we gather pollen!"
        case .build: return "Honey builds new chambers. Pick one, then choose its spot in the hive!"
        case .meadow: return "Our scouts find flowers out here. Read a dance right and she brings extra nectar!"
        case .goal: return "One goal a week. Reach it and the Queen pays in royal jelly!"
        case .season: return "Every good day moves the season along. Claim a reward at each step!"
        case .colony: return "Every bee and her job. They change jobs as they grow up!"
        }
    }
}

@MainActor
final class HuneeTips: ObservableObject {
    static let shared = HuneeTips()

    /// The place Hunee is explaining right now.
    @Published private(set) var showing: ExploreFeature?
    @Published private(set) var explained: Set<String> = Set(UserDefaults.standard.stringArray(forKey: HuneeTips.key) ?? [])
    private var afterwards: (() -> Void)?
    private static let key = "nectar.explained"

    private init() {}

    func hasExplained(_ feature: ExploreFeature) -> Bool { explained.contains(feature.rawValue) }

    /// Whether Hunee would speak if `feature` were opened now.
    func isDue(_ feature: ExploreFeature) -> Bool {
        HuneeTipScript.text(feature) != nil && !hasExplained(feature) && showing == nil
            && GameStore.shared.state.introDone && IntroDirector.shared.mode == .off
            && !FirstWeekDirector.shared.isReading
            // The morning report and the welcome back have the screen to themselves.
            && !GameStore.shared.hasNews
    }

    /// The player opened `feature`. Returns whether Hunee speaks; `then` runs when the bubble is closed.
    @discardableResult
    func opened(_ feature: ExploreFeature, then: (() -> Void)? = nil) -> Bool {
        guard isDue(feature) else { return false }
        afterwards = then
        showing = feature
        remember(feature)
        return true
    }

    /// Hunee has explained `feature` some other way, as in a first-week lesson.
    func remember(_ feature: ExploreFeature) {
        guard explained.insert(feature.rawValue).inserted else { return }
        UserDefaults.standard.set(Array(explained), forKey: HuneeTips.key)
    }

    func close() {
        guard showing != nil else { return }
        showing = nil
        let next = afterwards
        afterwards = nil
        next?()
    }

    /// The place was left with the bubble still up.
    func left(_ feature: ExploreFeature) {
        guard showing == feature else { return }
        afterwards = nil
        showing = nil
    }

    #if DEBUG
    func debugForget() {
        explained = []
        UserDefaults.standard.removeObject(forKey: HuneeTips.key)
    }
    #endif
}

extension FirstWeekFeature {
    /// The section a first-week lesson has explained by the time its arrow shows.
    var explains: ExploreFeature? {
        switch self {
        case .dance, .scouts: return .meadow
        case .colony: return .colony
        case .weeklyGoal: return .goal
        case .season: return .season
        case .raids: return nil
        }
    }
}

/// Hunee in the bottom corner with one bubble, over a lightly dimmed screen. A tap anywhere closes it.
struct HuneeTipLayer: View {
    /// The places this layer speaks for.
    let features: [ExploreFeature]
    /// Sheets are short in landscape, so Hunee is smaller there.
    var isCompact = false
    @ObservedObject private var tips = HuneeTips.shared
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let feature = tips.showing, features.contains(feature), let text = HuneeTipScript.text(feature) {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { tips.close() }
                    .accessibilityHidden(true)
                    .transition(.opacity)
                HStack(alignment: .bottom, spacing: 12) {
                    IntroCharacter(speaker: .huneeCalm)
                        .frame(width: height * 0.92, height: height)
                        .accessibilityHidden(true)
                    IntroBubble(speaker: .huneeCalm, tail: .side) {
                        VStack(alignment: .leading, spacing: 8) {
                            IntroSpeechText(text: AttributedString(text))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityLabel(Text(verbatim: "Hunee: \(text)"))
                            Button { tips.close() } label: { Image(systemName: "checkmark") }
                                .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .small))
                                .accessibilityLabel(Text("OK"))
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                    .padding(.bottom, isCompact ? 10 : 34)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                .frame(maxWidth: 560, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { tips.close() }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityAddTraits(.isModal)
                .onAppear { UIAccessibility.post(notification: .screenChanged, argument: nil) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .animation(.easeOut(duration: 0.25), value: tips.showing)
        // The bubble's paper is light, day and night.
        .environment(\.colorScheme, .light)
    }

    private var height: CGFloat {
        if typeSize.isAccessibilitySize { return 80 }
        return isCompact ? 96 : 150
    }
}

extension View {
    /// For a section that opens as a sheet: Hunee explains it the first time it comes up.
    func huneeExplains(_ feature: ExploreFeature) -> some View {
        overlay { HuneeTipLayer(features: [feature], isCompact: true) }
            .task {
                // After the sheet has risen.
                try? await Task.sleep(nanoseconds: 400_000_000)
                if !Task.isCancelled { HuneeTips.shared.opened(feature) }
            }
            .onDisappear { HuneeTips.shared.left(feature) }
    }
}

/// A small bouncing arrow over a tab the player has never opened. Every such tab has one.
struct TabArrow: ViewModifier {
    let feature: ExploreFeature
    let canShow: Bool
    @ObservedObject private var guide = HiveGuide.shared

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if canShow, !guide.hasExplored(feature) {
                IntroArrow()
                    .scaleEffect(0.7, anchor: .bottom)
                    .offset(y: -IntroArrow.size.height + 2)
                    .allowsHitTesting(false)
            }
        }
    }
}
