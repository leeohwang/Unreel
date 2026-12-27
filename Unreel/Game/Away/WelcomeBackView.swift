import SwiftUI

/// "Welcome back!", after a few hours away: the events that are on, a wasp attack if there
/// was one, and what the bees made in the meantime. AppShell shows it over the game tabs.
/// On a day's first visit the morning report shows instead (see `GameStore.hasNews`).
struct WelcomeBackView: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let news: AwayNews

    @State private var isIn = false
    /// The height of everything in the scrolling part, so a short list gets a short panel.
    @State private var contentHeight: CGFloat = 200

    private static let ribbonHeight: CGFloat = 50

    var body: some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            panel
                .overlay(alignment: .bottomLeading) { hunee }
                .overlay(alignment: .top) { ribbon }
                .padding(.vertical, 6)
                .scaleEffect(isIn || reduceMotion ? 1 : 0.8)
        }
        .dynamicTypeSize(.large)
        .onAppear {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) { isIn = true }
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { game.closeNews() }
    }

    private var ribbon: some View {
        Text("Welcome back!")
            .font(GameUI.font(28, weight: .black))
            .foregroundStyle(.white)
            .gameOutline(width: 1.5)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .frame(height: Self.ribbonHeight)
            .background { Ribbon() }
            .padding(.horizontal, -22)
            .accessibilityAddTraits(.isHeader)
    }

    private var panel: some View {
        VStack(spacing: 6) {
            Text("While you were away…")
                .font(GameUI.font(16))
            ScrollView {
                VStack(spacing: 10) {
                    HiveNewsCards(columns: 2)
                    if !news.isEmpty { gains }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(GeometryReader { proxy in
                    Color.clear.onChange(of: proxy.size.height, initial: true) { _, height in contentHeight = height }
                })
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: contentHeight)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameUI.Palette.edge.opacity(0.14)))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            Button { game.closeNews() } label: { Text("Okay").frame(minWidth: 110) }
                .buttonStyle(ChunkyButtonStyle())
        }
        .padding(.top, Self.ribbonHeight - 6)
        .gamePanel(cornerRadius: 22, padding: 12)
        .frame(maxWidth: 520)
    }

    /// Hunee leans in from the side, clear of the lists and the button.
    private var hunee: some View {
        IntroCharacter(speaker: .huneeCalm)
            .frame(height: 150)
            .offset(x: -100, y: 6)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: What the bees made

    private var gains: some View {
        VStack(spacing: 8) {
            NewsTitle(Text("Your bees were busy"))
            // Up to four in a row, and in the middle when there are fewer.
            let made = [news.nectar, news.honey, news.pollen, Double(news.beesHatched)].filter { $0 >= 1 }.count
            let columns = min(4, max(1, made + news.builds.count))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(maximum: 150), spacing: 8), count: columns), spacing: 8) {
                gain(.nectar, news.nectar)
                gain(.honey, news.honey)
                gain(.pollen, news.pollen)
                gain(.bees, Double(news.beesHatched))
                ForEach(Array(news.builds.enumerated()), id: \.offset) { _, built in
                    tile {
                        StructureIcon(kind: built.kind, level: built.level).frame(width: 34, height: 40)
                        Image(systemName: "arrow.up").font(.system(size: 13, weight: .black)).foregroundStyle(GameUI.Palette.green)
                        Text(verbatim: "\(built.level)").font(GameUI.font(20))
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(built.kind.name) level \(built.level)"))
                }
            }
        }
    }

    @ViewBuilder
    private func gain(_ resource: Art.Resource, _ amount: Double) -> some View {
        if amount >= 1 { tile { Amount(resource, amount, size: 20) } }
    }

    private func tile<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 5) { content() }
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameUI.Palette.tile))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 2))
    }
}

/// A red ribbon with folded ends, wider than the panel it lies on.
private struct Ribbon: View {
    var body: some View {
        ZStack {
            HStack {
                tail
                Spacer(minLength: 0)
                tail.scaleEffect(x: -1)
            }
            .padding(.horizontal, -26)
            .offset(y: 12)
            ChunkySlab(color: GameUI.Palette.red, radius: 7, lip: 3)
        }
        .accessibilityHidden(true)
    }

    private var tail: some View {
        RibbonTail()
            .fill(GameUI.Palette.red)
            .overlay { RibbonTail().fill(.black.opacity(0.3)) }
            .overlay { RibbonTail().stroke(GameUI.Palette.edge, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round)) }
            .frame(width: 52)
    }
}

/// The left end of a ribbon, with a notch cut into it.
private struct RibbonTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.35, y: rect.midY))
        path.closeSubpath()
        return path
    }
}
