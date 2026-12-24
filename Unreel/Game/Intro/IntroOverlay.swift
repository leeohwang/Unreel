import SwiftUI
import UIKit

/// The part of the intro that takes the screen: bubbles to read and the intro's own
/// bottom sheets. AppShell shows it over the tabs. While the player uses the hive it is
/// empty and lets every touch through.
struct IntroOverlay: View {
    @ObservedObject private var director = IntroDirector.shared

    var body: some View {
        ZStack {
            switch director.scene {
            case .off, .act:
                EmptyView()
            case .read(let line):
                dim(0.5)
                IntroReading(line: line).id(line.text)
            case .card(let card, let line):
                dim(0.4)
                IntroCardView(card: card, line: line).id(card)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: director.scene)
        // The intro's paper is light, day and night.
        .environment(\.colorScheme, .light)
    }

    /// Darkens the hive and keeps touches from it.
    private func dim(_ amount: Double) -> some View {
        Color.black.opacity(amount)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {}
            .accessibilityHidden(true)
            .transition(.opacity)
    }
}

// MARK: - Reading

/// A character in a bottom corner with a bubble beside it. A tap shows the rest of the text, the next one goes on.
private struct IntroReading: View {
    let line: IntroLine
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// How many letters show so far.
    @State private var shown = 0

    private var isComplete: Bool { shown >= line.text.count }
    private var isOnRight: Bool { line.speaker.isOnRight }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture { tapped() }
                .accessibilityHidden(true)
            HStack(alignment: .bottom, spacing: 18) {
                if !isOnRight { character }
                bubble
                if isOnRight { character }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .frame(maxWidth: 680)
        }
        .transition(.opacity)
        .task { await reveal() }
        .onAppear { UIAccessibility.post(notification: .screenChanged, argument: nil) }
        .accessibilityAddTraits(.isModal)
    }

    private var character: some View {
        let height: CGFloat = typeSize.isAccessibilitySize ? 110 : 190
        return IntroCharacter(speaker: line.speaker)
            .frame(width: height * 0.92, height: height)
            .contentShape(Rectangle())
            .onTapGesture { tapped() }
            .introDebugSkip(line.speaker)
            .accessibilityHidden(true)
    }

    private var bubble: some View {
        IntroBubble(speaker: line.speaker, tail: .side) {
            VStack(alignment: .leading, spacing: 12) {
                IntroSpeechText(text: revealed)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(Text(verbatim: "\(line.speaker.name): \(line.text)"))
                if let title = line.button {
                    Button { IntroDirector.shared.continueReading() } label: { Text(verbatim: title) }
                        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .regular, isWide: true))
                } else {
                    Button { tapped() } label: { Image(systemName: "chevron.right.2") }
                        .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .small))
                        .accessibilityLabel(Text(verbatim: IntroScript.continueLabel))
                        .opacity(isComplete ? 1 : 0)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .padding(.bottom, 46)
        // Taps on the bubble itself count too; its buttons still come first.
        .onTapGesture { tapped() }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// The whole text, with the letters still to come see-through so the lines never jump.
    private var revealed: AttributedString {
        var text = AttributedString(line.text)
        guard !isComplete else { return text }
        let from = text.index(text.startIndex, offsetByCharacters: max(shown, 0))
        text[from..<text.endIndex].foregroundColor = Color.clear
        return text
    }

    private func reveal() async {
        if reduceMotion || UIAccessibility.isVoiceOverRunning {
            shown = line.text.count
            return
        }
        while !isComplete {
            try? await Task.sleep(nanoseconds: 30_000_000)
            if Task.isCancelled { return }
            shown = min(shown + 2, line.text.count)
        }
    }

    private func tapped() {
        if !isComplete {
            shown = line.text.count
        } else if line.button == nil {
            IntroDirector.shared.continueReading()
        }
    }
}

// MARK: - Bubbles

/// A cream speech bubble with a thick dark edge and the speaker's name on a tag at the top.
struct IntroBubble<Content: View>: View {
    let speaker: IntroSpeaker
    /// The point toward the speaker, who stands beside the bubble or below it.
    enum Tail { case side, below }
    var tail: Tail = .below
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: speaker.isOnRight ? .trailing : .leading, spacing: -13) {
            nameTag
                .padding(.horizontal, 16)
                .zIndex(1)
            content()
                .padding(.horizontal, 16)
                .padding(.top, 22)
                .padding(.bottom, 14)
                .background {
                    RoundedRectangle(cornerRadius: 18, style: .continuous).fill(GameUI.Palette.panel)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(GameUI.Palette.edge, lineWidth: 2.5)
                        .allowsHitTesting(false)
                }
                .overlay(alignment: speaker.isOnRight ? .bottomTrailing : .bottomLeading) {
                    point
                }
        }
    }

    private var nameTag: some View {
        Text(verbatim: speaker.name)
            .font(GameUI.font(15))
            .foregroundStyle(.white)
            .gameOutline()
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(height: 26)
            .background {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(speaker.isOnRight ? GameUI.Palette.red : GameUI.Palette.honey)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(GameUI.Palette.edge, lineWidth: 2.5)
            }
            .accessibilityHidden(true)
    }

    /// Starts just inside the bubble, so it opens the edge above it.
    private var point: some View {
        ZStack {
            IntroBubbleTail().fill(GameUI.Palette.panel)
            IntroBubbleTail().stroke(GameUI.Palette.edge, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
        }
        .frame(width: 30, height: 20)
        .rotationEffect(.degrees(tail == .below ? 0 : (speaker.isOnRight ? -90 : 90)))
        .offset(x: (speaker.isOnRight ? -1 : 1) * (tail == .below ? 60 : -22), y: tail == .below ? 17 : -34)
        .allowsHitTesting(false)
    }
}

/// What a character says. Grows with the text size the player has set.
struct IntroSpeechText: View {
    let text: AttributedString
    @ScaledMetric(relativeTo: .headline) private var size: CGFloat = 17

    init(text: AttributedString) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(GameUI.font(size, weight: .bold))
            .foregroundStyle(Art.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Two sides of a triangle. The top stays open, so its edge has no line there.
private struct IntroBubbleTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}

extension View {
    /// Debug builds only: holding a finger on Hunee ends the intro.
    @ViewBuilder
    func introDebugSkip(_ speaker: IntroSpeaker) -> some View {
        #if DEBUG
        if speaker.isOnRight {
            self
        } else {
            simultaneousGesture(LongPressGesture(minimumDuration: 1).onEnded { _ in IntroDirector.shared.debugSkip() })
        }
        #else
        self
        #endif
    }
}
