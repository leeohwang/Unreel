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
                                arrow(for: pointer, at: end, screen: screen)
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
                            .frame(maxWidth: linePlace(for: pointers) == .bottomLeading ? 320 : 350)
                            .padding(.horizontal, 12)
                            .padding(.top, lineTop)
                            .padding(.bottom, 8)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: linePlace(for: pointers))
                            // In a new place it is a new line: the old one never jumps there with its old words.
                            .id(linePlace(for: pointers) == .bottomLeading ? "sheet" : linePlace(for: pointers) == .bottom ? "bottom" : "top")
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
    /// need that room, as does the arrow over a chamber, and in a sheet the things to tap
    /// start at the top. It goes by what the line is about, so that it moves when the words change.
    private func linePlace(for pointers: [IntroPointer]) -> Alignment {
        switch pointers.first {
        case .buildRow, .finishNow, .upgrade: return .bottomLeading
        case .confirm, .structure: return .bottom
        case .buildButton, .todayTab: return .top
        case nil: return guide.placement == nil ? .top : .bottom
        }
    }

    @ViewBuilder
    private func arrow(for pointer: IntroPointer, at end: CGPoint, screen: CGSize) -> some View {
        let x = min(max(end.x, 26), max(screen.width - 26, 26))
        switch pointer {
        case .buildRow, .finishNow, .upgrade:
            WhenSheetIsUp { IntroArrow().position(x: x, y: end.y - IntroArrow.size.height / 2) }
        case .buildButton:
            IntroArrow().besideBuild(tip: end)
        default:
            IntroArrow().position(x: x, y: end.y - IntroArrow.size.height / 2)
        }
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
            guard let frame = guide.frames[.buildButton], frame.width > 1 else { return nil }
            return CGPoint(x: frame.minX - 2, y: frame.midY)
        case .confirm:
            // Drawn on the tick itself (PlacingControls), see `IntroChamberArrow`.
            return nil
        case .structure:
            return nil
        case .todayTab:
            return top(of: .todayTab) ?? CGPoint(x: screen.width * 0.44, y: screen.height - bottom - 64)
        case .buildRow(let kind):
            return inSheet(.buildItem(kind), screen: screen)
        case .finishNow(let id):
            // Once it is finished another button takes its place.
            guard game.state.build(for: id) != nil else { return nil }
            return inSheet(.finishNow(id), screen: screen)
        case .upgrade(let id):
            guard game.state.build(for: id) == nil else { return nil }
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

/// The intro's arrow over a chamber. It is part of the hive screen: `IntroWindow` is redrawn
/// late while the camera moves, and there the arrow would trail behind what it points at.
struct IntroChamberArrow: View {
    @ObservedObject private var director = IntroDirector.shared
    @ObservedObject private var guide = HiveGuide.shared
    @ObservedObject private var game = GameStore.shared

    var body: some View {
        HiveOverlay {
            // Its sheet covers the chamber once it is open.
            if guide.openSheet == nil, let id = target, let top = guide.screenPoint(for: id) {
                IntroArrow()
                    // Above the countdown while builders are at work.
                    .position(x: top.x, y: top.y - (game.state.build(for: id) == nil ? 0 : 44) - IntroArrow.size.height / 2)
                    .transition(.identity)
                    .transaction { $0.animation = nil }
            }
        }
        .allowsHitTesting(false)
    }

    private var target: UUID? {
        guard case .act(_, let pointers, _) = director.scene else { return nil }
        for case .structure(let id, _) in pointers { return id }
        return nil
    }
}

/// Shows an arrow at something in a sheet only once the sheet has come up. SwiftUI reports
/// the frames in a sheet as they will be at the end, so until then the arrow would float
/// over the hive where the button is going to be.
private struct WhenSheetIsUp<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        TimelineView(.animation) { _ in
            if isUp { content() }
        }
    }

    /// UIKit says so about half a second after the sheet starts to rise. Its place on the way up can't be read.
    private var isUp: Bool {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        guard var top = windows.first(where: { $0.windowLevel == .normal && $0.rootViewController?.presentedViewController != nil })?
            .rootViewController?.presentedViewController else { return false }
        while let next = top.presentedViewController { top = next }
        return !top.isBeingPresented && !top.isBeingDismissed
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

    /// Left of the Build button, pointing right: above it the arrow would cover the count of free builders.
    func besideBuild(tip: CGPoint) -> some View {
        rotationEffect(.degrees(-90)).position(x: tip.x - IntroArrow.size.height / 2, y: tip.y)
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
