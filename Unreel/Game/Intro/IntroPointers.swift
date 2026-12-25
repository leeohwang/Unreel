import SwiftUI

/// The arrows and short lines that float over the hive and its sheets while the player
/// does something. Shown in `IntroWindow`, so nothing here can be touched.
struct IntroPointerLayer: View {
    @ObservedObject private var director = IntroDirector.shared
    @ObservedObject private var shell = Shell.shared
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var guide = HiveGuide.shared

    var body: some View {
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            let screen = CGSize(width: proxy.size.width + safe.leading + safe.trailing,
                                height: proxy.size.height + safe.top + safe.bottom)
            ZStack(alignment: .top) {
                if !shell.showInstagram, case .act(let line, let pointers, let showsHand) = director.scene {
                    HiveOverlay {
                        ForEach(pointers, id: \.self) { pointer in
                            // No arrow until the thing it points at is on the screen: an arrow
                            // in a guessed place points at the wrong button.
                            if let end = tip(of: pointer, screen: screen, bottom: safe.bottom) {
                                IntroArrow()
                                    .position(x: min(max(end.x, 26), max(screen.width - 26, 26)), y: end.y - IntroArrow.size.height / 2)
                                    // An arrow is where its target is, at once. When the target changes
                                    // the old arrow must not fade out or slide over the old button.
                                    .transition(.identity)
                                    .transaction { $0.animation = nil }
                            }
                        }
                        if showsHand, let spot = HiveGuide.shared.placementPoint {
                            IntroHand().position(x: spot.x + 14, y: spot.y + 62)
                        }
                    }
                    if let line {
                        IntroSmallLine(line: line)
                            .frame(maxWidth: guide.openSheet == nil ? 350 : 320)
                            .padding(.horizontal, 12)
                            .padding(.top, lineTop)
                            .padding(.bottom, 8)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: linePlace)
                            .transition(.opacity)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .animation(.easeInOut(duration: 0.25), value: director.scene)
        }
        .ignoresSafeArea(.keyboard)
        .environment(\.colorScheme, .light)
        .allowsHitTesting(false)
    }

    /// Between the badge and the bars. While something is being placed, its tick and cross
    /// need that room, and in a sheet the things to tap start at the top.
    private var linePlace: Alignment {
        if guide.openSheet != nil { return .bottomLeading }
        return guide.placement == nil ? .top : .bottom
    }

    /// Below the banner that shows while the hive sleeps.
    private var lineTop: CGFloat {
        12 + (game.isAsleep ? 44 : 0)
    }

    /// Where the tip of an arrow goes, in the coordinates of `HiveOverlay`.
    private func tip(of pointer: IntroPointer, screen: CGSize, bottom: CGFloat) -> CGPoint? {
        let guide = HiveGuide.shared
        switch pointer {
        case .buildButton:
            // The build list covers the button while it is open.
            guard guide.openSheet == nil else { return nil }
            return top(of: .buildButton) ?? CGPoint(x: screen.width - 49, y: screen.height - bottom - 100)
        case .confirm:
            return top(of: .confirmPlacement)
        case .structure(let id, _):
            // Its sheet covers it once it is open.
            guard guide.openSheet == nil, let top = guide.screenPoint(for: id) else { return nil }
            // Above the countdown while builders are at work.
            return game.state.build(for: id) == nil ? top : CGPoint(x: top.x, y: top.y - 24)
        case .todayTab:
            return top(of: .todayTab) ?? CGPoint(x: screen.width * 0.44, y: screen.height - bottom - 64)
        case .buildRow(let kind):
            return inSheet(.buildItem(kind), screen: screen)
        case .finishNow(let id):
            return inSheet(.finishNow(id), screen: screen)
        case .upgrade(let id):
            return inSheet(.upgrade(id), screen: screen)
        }
    }

    private func top(of control: HiveControl) -> CGPoint? {
        guard let frame = HiveGuide.shared.frames[control], frame.width > 1 else { return nil }
        return CGPoint(x: frame.midX, y: frame.minY - 2)
    }

    /// Things in a sheet. When the guide knows where one is, the arrow points at
    /// it, or at the bottom of the screen if it has to be scrolled up. Otherwise the arrow
    /// points into the sheet from above, and the bright outline in the sheet does the rest.
    private func inSheet(_ control: HiveControl, screen: CGSize) -> CGPoint? {
        guard HiveGuide.shared.openSheet != nil, let frame = HiveGuide.shared.frames[control], frame.width > 1 else { return nil }
        // To the right, where it covers no text.
        return CGPoint(x: frame.minX + frame.width * 0.84, y: min(max(frame.minY + 6, 76), screen.height - 30))
    }
}

/// The bouncing arrow. Points down; the tip is at the bottom middle of its frame.
struct IntroArrow: View {
    static let size = CGSize(width: 46, height: 72)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            // Quick up, soft landing. Worked out from the clock, so following the camera never disturbs it.
            let t = timeline.date.timeIntervalSinceReferenceDate
            let hop = reduceMotion ? 0 : abs(sin(t * 4)) * 14
            picture
                .frame(width: 46, height: 54)
                .offset(y: -CGFloat(hop))
                .frame(width: IntroArrow.size.width, height: IntroArrow.size.height, alignment: .bottom)
        }
        .frame(width: IntroArrow.size.width, height: IntroArrow.size.height)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var picture: some View {
        if IntroArt.hasArrow {
            Image(IntroArt.arrowName).resizable().scaledToFit()
        } else {
            IntroArrowShape()
                .fill(Art.Resource.honey.color)
                .overlay(IntroArrowShape().stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineJoin: .round)))
                .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
        }
    }
}

private struct IntroArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * w, y: rect.minY + y * h) }
        var path = Path()
        path.move(to: p(0.30, 0.03))
        path.addLine(to: p(0.70, 0.03))
        path.addLine(to: p(0.70, 0.45))
        path.addLine(to: p(0.97, 0.45))
        path.addLine(to: p(0.50, 0.98))
        path.addLine(to: p(0.03, 0.45))
        path.addLine(to: p(0.30, 0.45))
        path.closeSubpath()
        return path
    }
}

/// A hand that shows once how to drag, then fades.
private struct IntroHand: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasMoved = false
    @State private var isShowing = false

    var body: some View {
        picture
            .frame(width: 58, height: 58)
            .offset(x: hasMoved ? 46 : 0, y: hasMoved ? 24 : 0)
            .opacity(isShowing ? 1 : 0)
            .accessibilityHidden(true)
            .task {
                withAnimation(.easeOut(duration: 0.25)) { isShowing = true }
                guard await pause(0.7) else { return }
                if !reduceMotion {
                    withAnimation(.easeInOut(duration: 0.9)) { hasMoved = true }
                    guard await pause(1.2) else { return }
                    withAnimation(.easeInOut(duration: 0.7)) { hasMoved = false }
                }
                guard await pause(1.2) else { return }
                withAnimation(.easeIn(duration: 0.4)) { isShowing = false }
            }
    }

    private func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        return !Task.isCancelled
    }

    @ViewBuilder
    private var picture: some View {
        if IntroArt.hasHand {
            Image(IntroArt.handName).resizable().scaledToFit()
        } else {
            Image(systemName: "hand.point.up.left.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.6), radius: 3, y: 2)
        }
    }
}

/// A small portrait with one line beside it, out of the way at the top.
private struct IntroSmallLine: View {
    let line: IntroLine

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            IntroCharacter(speaker: line.speaker)
                .frame(width: 66, height: 72)
            Text(verbatim: line.text)
                .font(GameUI.font(15, weight: .bold))
                .foregroundStyle(Art.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 6)
        .padding(.trailing, 14)
        .padding(.vertical, 6)
        .background { RoundedRectangle(cornerRadius: 20).fill(GameUI.Palette.panel).shadow(color: .black.opacity(0.25), radius: 5, y: 2) }
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(GameUI.Palette.edge, lineWidth: 2.5))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}
