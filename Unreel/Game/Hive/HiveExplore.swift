import SwiftUI

// Arrows after the intro. The intro ends by pointing at Today and Build for a moment, and
// the first week points at each day's new thing for a few seconds. After that a new player
// is on their own, with a screen full of buttons they have never pressed. So one bouncing
// arrow stays: it points at the first thing in the list below that the player has not
// tried yet and that is open to them right now, and moves on to the next once they have.
// The tabs along the bottom are apart from that: every tab never opened has a small arrow
// of its own, all at once, until it is opened (TabArrow in HuneeTips.swift).
// It is gone for good when everything has been tried, and it stops pointing at a thing the
// player has passed over on several visits.

/// The things a new player should try, in the order the arrow leads to them.
enum ExploreFeature: String, CaseIterable, Hashable {
    /// Tapping a chamber's bubble.
    case collect
    /// The checklist, where nectar comes from.
    case today
    case build
    /// The meadow map and the scouts' dances.
    case meadow
    case goal
    case season
    /// The colony's jobs and the field guide, behind the bee count.
    case colony
    /// The evening journal.
    case journal
    /// Instagram itself, with Reels blocked.
    case instagram

    /// Whether the thing sits at the top of the screen, so the arrow stands below it and points up.
    var isAtTop: Bool { self == .goal || self == .colony }
    /// A tab of the strip along the bottom, which has its own arrow.
    var isTab: Bool { self == .today || self == .journal || self == .instagram }
}

extension View {
    /// Marks this control as the place to try `feature`: the arrow can find it, and a tap
    /// on it counts as having tried it.
    func explores(_ feature: ExploreFeature) -> some View {
        hiveFrame(.explore(feature))
            .simultaneousGesture(TapGesture().onEnded {
                if GameStore.shared.state.introDone { HiveGuide.shared.markExplored(feature) }
            })
    }
}

/// The one bouncing arrow of the hive screen once the intro is over.
struct NextActionArrow: View {
    let canShow: Bool
    /// A builder team is free and there is honey for something.
    let canBuildNow: Bool
    @EnvironmentObject private var game: GameStore
    @ObservedObject private var guide = HiveGuide.shared
    @ObservedObject private var firstWeek = FirstWeekDirector.shared

    private struct Target: Equatable {
        var feature: ExploreFeature?
        var tip: CGPoint
        var pointsUp = false
    }

    var body: some View {
        let target = canShow && !guide.arrowRests ? self.target : nil
        HiveOverlay {
            if let target {
                arrow(at: target)
                    // The arrow is where its target is, at once: it never slides or fades between two.
                    .transaction { $0.animation = nil }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: seasonClaims, initial: true) { _, count in guide.seasonClaimsChanged(to: count) }
        .onChange(of: target?.feature, initial: true) { _, feature in
            if let feature { guide.arrowShown(at: feature) }
        }
    }

    @ViewBuilder
    private func arrow(at target: Target) -> some View {
        let tip = target.tip
        if target.feature == .build {
            IntroArrow().besideBuild(tip: tip)
        } else if target.pointsUp {
            IntroArrow().rotationEffect(.degrees(180))
                .position(x: tip.x, y: tip.y + IntroArrow.size.height / 2)
        } else if tip.y >= IntroArrow.size.height {
            IntroArrow().position(x: tip.x, y: tip.y - IntroArrow.size.height / 2)
        } else {
            // No room above, as over a tall Queen's Chamber: point at the bubble from its left.
            IntroArrow().rotationEffect(.degrees(-90))
                .position(x: tip.x - CollectBubble.size.width / 2 - 4 - IntroArrow.size.height / 2,
                          y: tip.y + 6 + CollectBubble.size.width / 2)
        }
    }

    private var seasonClaims: Int {
        game.state.seasonOpen ? game.seasonProgress?.claimable.count ?? 0 : 0
    }

    private var target: Target? {
        // The first week's own arrow has the screen while it shows.
        guard firstWeek.pointing == nil else { return nil }
        for feature in ExploreFeature.allCases where !feature.isTab && guide.mayPoint(at: feature) && isOpen(feature) {
            if feature == .collect {
                let state = game.state
                for what in Harvest.allCases where state.showsCollect(what) && !state.storesFull(for: what) {
                    if let point = guide.bubblePoint(for: what) { return Target(feature: .collect, tip: point) }
                }
                continue
            }
            guard let frame = guide.frames[.explore(feature)], frame.width > 1 else { continue }
            if feature == .build { return Target(feature: feature, tip: CGPoint(x: frame.minX - 2, y: frame.midY)) }
            return feature.isAtTop
                ? Target(feature: feature, tip: CGPoint(x: frame.midX, y: frame.maxY + 2), pointsUp: true)
                : Target(feature: feature, tip: CGPoint(x: frame.midX, y: frame.minY - 2))
        }
        // Everything has been tried: only a season reward that just became claimable gets an arrow.
        if seasonClaims > guide.seasonClaimsSeen, let frame = guide.frames[.seasonButton], frame.width > 1 {
            return Target(feature: nil, tip: CGPoint(x: frame.midX, y: frame.minY - 2))
        }
        return nil
    }

    /// Whether `feature` has something for the player at this moment.
    private func isOpen(_ feature: ExploreFeature) -> Bool {
        let state = game.state
        switch feature {
        case .collect: return true
        case .today, .journal, .instagram: return false
        case .build: return canBuildNow
        case .meadow: return state.unlocked(.dance)
        case .goal: return state.unlocked(.weeklyGoal) && state.week?.goal == nil
        case .season: return state.seasonOpen
        case .colony: return state.unlocked(.colony)
        }
    }
}
