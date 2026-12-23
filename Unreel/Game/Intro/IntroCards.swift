import SwiftUI
import UIKit
import UserNotifications

/// One of the intro's own bottom sheets. They are part of the overlay rather than real
/// sheets, so they can't be swiped away.
struct IntroCardView: View {
    let card: IntroCard
    let line: IntroLine
    /// The height of everything in the panel, which scrolls when there isn't room for it.
    @State private var contentHeight: CGFloat = 320

    var body: some View {
        VStack(spacing: -10) {
            Spacer(minLength: 0)
            speech
            ScrollView {
                VStack(alignment: .leading, spacing: 16) { content }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 14)
                    .background(GeometryReader { proxy in
                        Color.clear.onChange(of: proxy.size.height, initial: true) { _, height in contentHeight = height }
                    })
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: contentHeight)
            .background {
                ZStack {
                    UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24)
                        .fill(LinearGradient(colors: [GameUI.Palette.panel, GameUI.Palette.panelDeep], startPoint: .top, endPoint: .bottom))
                    UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24)
                        .strokeBorder(GameUI.Palette.edge, lineWidth: 2.5)
                }
                // Only the top edge shows; the others are just off the screen.
                .padding(.horizontal, -3)
                .padding(.bottom, -3)
                .ignoresSafeArea(edges: .bottom)
            }
            // The keyboard may leave little room: the panel gets it before the bubble does.
            .layoutPriority(1)
        }
        .foregroundStyle(Art.ink)
        .tint(Art.Resource.honey.color)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .onAppear { UIAccessibility.post(notification: .screenChanged, argument: nil) }
        .accessibilityAddTraits(.isModal)
    }

    private var speech: some View {
        HStack(alignment: .bottom, spacing: 6) {
            IntroCharacter(speaker: line.speaker)
                .frame(width: 104, height: 113)
                .introDebugSkip(line.speaker)
                .accessibilityHidden(true)
            IntroBubble(speaker: line.speaker) {
                IntroSpeechText(text: AttributedString(line.text))
                    .accessibilityLabel(Text(verbatim: "\(line.speaker.name): \(line.text)"))
            }
            .padding(.bottom, 26)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    @ViewBuilder
    private var content: some View {
        switch card {
        case .task: IntroTaskCard()
        case .tick: IntroTickCard()
        case .name: IntroNameCard()
        case .sleep: IntroSleepCard()
        }
    }
}

// MARK: - The first task

private struct IntroTaskCard: View {
    @State private var title = ""
    @FocusState private var isTyping: Bool

    private var isLongEnough: Bool { IntroDirector.trimmed(title).count >= IntroDirector.shortestTask }

    var body: some View {
        ZStack(alignment: .leading) {
            if title.isEmpty {
                IntroIdeaReel()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            TextField("", text: $title)
                .focused($isTyping)
                .submitLabel(.done)
                .onSubmit(add)
                .accessibilityLabel(Text("Your task for today"))
                .accessibilityHint(Text(verbatim: "\(IntroScript.taskPrefix) \(IntroScript.taskIdeas[0])"))
        }
        .font(GameUI.font(19, weight: .bold))
        .introField()
        .contentShape(Rectangle())
        .onTapGesture { isTyping = true }

        Button(action: add) { Text(verbatim: IntroScript.taskButton) }
            .buttonStyle(IntroCardStyle.confirm)
            .disabled(!isLongEnough)
    }

    private func add() {
        guard isLongEnough else { return }
        isTyping = false
        IntroDirector.shared.addTask(title)
    }
}

/// "i.e." stays put while example tasks roll by behind it, one at a time, like the reel
/// of a slot machine. It is gone, and stops, as soon as something is typed.
private struct IntroIdeaReel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0

    private let ideas = IntroScript.taskIdeas

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(verbatim: IntroScript.taskPrefix)
            ZStack(alignment: .leading) {
                // Keeps the window as large as the longest idea.
                Text(verbatim: ideas.max { $0.count < $1.count } ?? "").hidden()
                Text(verbatim: ideas[index % max(ideas.count, 1)])
                    .id(index)
                    .transition(roll)
            }
            .clipped()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(Art.ink.opacity(0.5))
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if Task.isCancelled { return }
                withAnimation(reduceMotion ? .easeInOut(duration: 0.4) : .spring(response: 0.5, dampingFraction: 0.78)) {
                    index += 1
                }
            }
        }
    }

    private var roll: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .bottom), removal: .move(edge: .top))
    }
}

/// The task as one big row to tick.
private struct IntroTickCard: View {
    @ObservedObject private var director = IntroDirector.shared
    @ObservedObject private var game = GameStore.shared

    var body: some View {
        let task = director.firstTask
        let isDone = task?.isDone ?? false
        Button { director.tick() } label: {
            HStack(spacing: 14) {
                checkbox(isDone: isDone)
                Text(verbatim: task?.title ?? "")
                    .font(GameUI.font(19, weight: .bold))
                    .strikethrough(isDone)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(Art.ink)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { ChunkySlab(color: isDone ? GameUI.Palette.tile : GameUI.Palette.honey, radius: 14, lip: 5) }
            .padding(.bottom, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDone)
        .accessibilityLabel(Text("Tick \(task?.title ?? "")"))
        .overlay(alignment: .topLeading) {
            if !isDone {
                IntroArrow()
                    .offset(x: 9, y: -IntroArrow.size.height + 14)
                    .allowsHitTesting(false)
            }
        }
        // Room for the arrow.
        .padding(.top, 40)
    }

    private func checkbox(isDone: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isDone ? GameUI.Palette.green : Color.white)
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(GameUI.Palette.edge, lineWidth: 2.5)
            if isDone {
                Image(systemName: "checkmark")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(.white)
                    .gameOutline()
            }
        }
        .frame(width: 34, height: 34)
    }
}

// MARK: - The hive's name

private struct IntroNameCard: View {
    @State private var name = IntroScript.nameSuggestion
    @FocusState private var isTyping: Bool

    var body: some View {
        HStack {
            TextField(IntroScript.nameSuggestion, text: $name)
                .font(GameUI.font(19, weight: .bold))
                .focused($isTyping)
                .submitLabel(.done)
                .onSubmit(save)
                .accessibilityLabel(Text("Hive name"))
                .onChange(of: name) { _, new in
                    // As long as the game keeps.
                    if new.count > 24 { name = String(new.prefix(24)) }
                }
            if !name.isEmpty {
                Button {
                    name = ""
                    isTyping = true
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Art.ink.opacity(0.4))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear"))
            }
        }
        .introField()

        Button(action: save) { Text(verbatim: IntroScript.nameButton) }
            .buttonStyle(IntroCardStyle.confirm)
    }

    private func save() {
        isTyping = false
        IntroDirector.shared.nameHive(name)
    }
}

// MARK: - Sleep

private struct IntroSleepCard: View {
    @State private var offersHealth = HealthData.isAvailable && !HealthData.hasAsked
    @State private var offersAlerts = false
    @State private var isAsking = false

    var body: some View {
        VStack(spacing: 10) { SleepTargetRows() }
            .font(GameUI.font(16, weight: .bold))
            .introField()

        if offersHealth {
            HealthConnectButton { offersHealth = false }
                .buttonStyle(IntroCardStyle.option)
        }
        if offersAlerts {
            Button { askForAlerts() } label: {
                Label { Text(verbatim: IntroScript.alertsButton) } icon: { Image(systemName: "bell.fill") }
            }
            .buttonStyle(IntroCardStyle.option)
            .disabled(isAsking)
        }

        Button { IntroDirector.shared.sleepIsSet() } label: { Text(verbatim: IntroScript.sleepButton) }
            .buttonStyle(IntroCardStyle.confirm)
            .task { offersAlerts = await GameAlerts.status() == .notDetermined }
    }

    private func askForAlerts() {
        isAsking = true
        Task {
            // Whatever the answer is, it is asked only once.
            _ = await GameAlerts.requestPermission()
            offersAlerts = false
            isAsking = false
        }
    }
}

// MARK: - Looks

private enum IntroCardStyle {
    /// The button that finishes a card.
    static var confirm: ChunkyButtonStyle { ChunkyButtonStyle(color: GameUI.Palette.green, size: .large, isWide: true) }
    /// Something the player may also do.
    static var option: ChunkyButtonStyle { ChunkyButtonStyle(color: GameUI.Palette.blue, size: .regular, isWide: true) }
}

private extension View {
    /// A white box set into the panel, with a dark edge.
    func introField() -> some View {
        padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    // The darker shape shows as a shadow along the top.
                    RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color(red: 0.86, green: 0.83, blue: 0.76))
                    RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white).padding(.top, 6)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(GameUI.Palette.edge, lineWidth: 2.5)
                    .allowsHitTesting(false)
            }
    }
}
