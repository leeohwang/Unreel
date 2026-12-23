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

/// A character at the bottom with a bubble above. A tap shows the rest of the text, the next one goes on.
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
            VStack(alignment: isOnRight ? .trailing : .leading, spacing: 0) {
                bubble
                character
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
            .frame(maxWidth: 520)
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
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: line.speaker.name)
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(isOnRight ? Color(red: 0.70, green: 0.20, blue: 0.16) : Color(red: 0.62, green: 0.38, blue: 0.04))
                .accessibilityHidden(true)
            Text(revealed)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Art.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(Text(verbatim: "\(line.speaker.name): \(line.text)"))
            if let title = line.button {
                Button { IntroDirector.shared.continueReading() } label: { Text(verbatim: title) }
                    .buttonStyle(HoneyButtonStyle())
            } else {
                Button { tapped() } label: {
                    HStack(spacing: 5) {
                        Text(verbatim: IntroScript.tapToContinue)
                        Image(systemName: "chevron.right.2")
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Art.ink.opacity(0.65))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .opacity(isComplete ? 1 : 0)
                .accessibilityLabel(Text(verbatim: IntroScript.continueLabel))
            }
        }
        .padding(18)
        .background(Art.comb, in: RoundedRectangle(cornerRadius: 24))
        .overlay(alignment: isOnRight ? .bottomTrailing : .bottomLeading) {
            IntroBubbleTail()
                .fill(Art.comb)
                .frame(width: 30, height: 18)
                .offset(x: isOnRight ? -70 : 70, y: 17)
        }
        .padding(.bottom, 20)
        .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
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

private struct IntroBubbleTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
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
