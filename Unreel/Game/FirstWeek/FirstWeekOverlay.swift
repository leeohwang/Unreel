import SwiftUI
import UIKit

/// The part of the first week that takes the screen: Hunee's bubbles over the dimmed
/// hive. AppShell shows it over the tabs. When nothing is being read it is empty and
/// lets every touch through.
struct FirstWeekOverlay: View {
    @ObservedObject private var director = FirstWeekDirector.shared

    var body: some View {
        ZStack {
            if let line = director.line {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .accessibilityHidden(true)
                    .transition(.opacity)
                FirstWeekReading(line: line).id(line.text)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: director.line)
        // The bubbles' paper is light, day and night.
        .environment(\.colorScheme, .light)
    }
}

/// A character in a bottom corner with a bubble beside it, as in the intro. A tap shows
/// the rest of the text, the next one goes on.
private struct FirstWeekReading: View {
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
            .accessibilityHidden(true)
    }

    private var bubble: some View {
        IntroBubble(speaker: line.speaker, tail: .side) {
            VStack(alignment: .leading, spacing: 12) {
                IntroSpeechText(text: revealed)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(Text(verbatim: "\(line.speaker.name): \(line.text)"))
                Button { tapped() } label: { Image(systemName: "chevron.right.2") }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green, size: .small))
                    .accessibilityLabel(Text(verbatim: IntroScript.continueLabel))
                    .opacity(isComplete ? 1 : 0)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.bottom, 46)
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
        if !isComplete { shown = line.text.count } else { FirstWeekDirector.shared.continueReading() }
    }
}

// MARK: - The arrow at the new thing

private struct FirstWeekSpotlight: ViewModifier {
    let feature: FirstWeekFeature
    /// Whether the arrow stands below the view and points up (for things at the top of the screen).
    let below: Bool
    @ObservedObject private var director = FirstWeekDirector.shared

    func body(content: Content) -> some View {
        content
            .overlay(alignment: below ? .bottom : .top) {
                if director.pointing == feature {
                    IntroArrow()
                        .rotationEffect(.degrees(below ? 180 : 0))
                        .offset(y: (below ? 1 : -1) * (IntroArrow.size.height - 4))
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .simultaneousGesture(TapGesture().onEnded { director.used(feature) })
    }
}

extension View {
    /// Lets the first week point its arrow at this view on the day `feature` is new.
    func firstWeekSpotlight(_ feature: FirstWeekFeature, below: Bool = false) -> some View {
        modifier(FirstWeekSpotlight(feature: feature, below: below))
    }
}
