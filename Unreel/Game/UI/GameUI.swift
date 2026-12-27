import SwiftUI

// The shared look of every game screen: chunky buttons with a lip, bold rounded
// numbers with a dark edge, resource bars, cream panels with a thick wax border.
//
// Rules for screens that use this kit:
// - Say it with a number and a symbol, not a sentence. "+40" and the nectar
//   drop, never "This pays 40 nectar". Use `Amount`.
// - No subtitles or captions unless the player cannot act without them.
// - The game is LANDSCAPE (Instagram, opened over it, is portrait). Lay screens
//   out for a wide, short phone: side-by-side columns, nothing taller than ~330pt
//   without scrolling.
// - Resources are stacked bars at the top right, the hive's badge is at the top
//   left, and the big action buttons sit in the bottom corners.
// - Ask "are you sure?" with `gameConfirm`, never a system alert or dialog.
// - Every tappable thing is a `ChunkyButtonStyle` button or a `TileButton`.
//
// Everything here is drawn in code. The colors live in `GameUI.Palette`.

enum GameUI {
    enum Palette {
        /// The dark wax line around buttons, bars and panels.
        static let edge = Color(red: 0.22, green: 0.13, blue: 0.04)
        static let panel = Color(red: 0.99, green: 0.94, blue: 0.80)
        static let panelDeep = Color(red: 0.93, green: 0.83, blue: 0.62)
        static let header = Color(red: 0.60, green: 0.38, blue: 0.14)
        static let track = Color(red: 0.16, green: 0.10, blue: 0.04).opacity(0.72)
        static let honey = Color(red: 0.98, green: 0.72, blue: 0.13)
        static let green = Color(red: 0.42, green: 0.76, blue: 0.22)
        static let red = Color(red: 0.90, green: 0.27, blue: 0.20)
        static let blue = Color(red: 0.27, green: 0.62, blue: 0.93)
        static let gray = Color(red: 0.62, green: 0.60, blue: 0.56)
        static let tile = Color(red: 0.95, green: 0.88, blue: 0.70)
    }

    /// The heavy rounded type used for titles, labels and numbers.
    static func font(_ size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    /// 12,345 without decimals.
    static func whole(_ value: Double) -> String {
        let n = Int(value.rounded(.down))
        return n.formatted(.number.grouping(.automatic))
    }
}

extension View {
    /// White text with a dark edge, readable over the world and over buttons.
    func gameOutline(_ color: Color = GameUI.Palette.edge, width: CGFloat = 1) -> some View {
        self
            .shadow(color: color, radius: 0, x: width, y: width)
            .shadow(color: color, radius: 0, x: -width, y: width)
            .shadow(color: color, radius: 0, x: width, y: -width)
            .shadow(color: color, radius: 0, x: -width, y: -width)
            .shadow(color: color.opacity(0.9), radius: 0, x: 0, y: width * 2)
    }

    /// A cream panel with a thick wax border: sheets, cards, lists.
    func gamePanel(cornerRadius: CGFloat = 18, padding: CGFloat = 14) -> some View {
        self
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(LinearGradient(colors: [GameUI.Palette.panel, GameUI.Palette.panelDeep], startPoint: .top, endPoint: .bottom))
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(GameUI.Palette.edge, lineWidth: 2.5)
            }
            .foregroundStyle(Art.ink)
    }
}

// MARK: Buttons

/// The game's button: a colored slab with a lighter top, a darker lip underneath
/// and a dark edge. It sinks onto its lip when pressed.
struct ChunkyButtonStyle: ButtonStyle {
    enum Size {
        case small, regular, large

        var font: CGFloat { self == .small ? 14 : (self == .regular ? 17 : 21) }
        var vertical: CGFloat { self == .small ? 7 : (self == .regular ? 11 : 15) }
        var horizontal: CGFloat { self == .small ? 12 : (self == .regular ? 18 : 22) }
        var lip: CGFloat { self == .small ? 3 : (self == .regular ? 4 : 5) }
        var radius: CGFloat { self == .small ? 10 : (self == .regular ? 13 : 16) }
    }

    var color: Color = GameUI.Palette.green
    var size: Size = .regular
    /// Stretch to the width on offer.
    var isWide = false

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let fill = isEnabled ? color : GameUI.Palette.gray
        let pressed = configuration.isPressed
        return configuration.label
            .font(GameUI.font(size.font))
            .foregroundStyle(.white)
            .gameOutline()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.vertical, size.vertical)
            .padding(.horizontal, size.horizontal)
            .frame(maxWidth: isWide ? .infinity : nil)
            .background {
                ChunkySlab(color: fill, radius: size.radius, lip: size.lip, isPressed: pressed)
            }
            .offset(y: pressed ? size.lip - 1 : 0)
            .padding(.bottom, size.lip)
            .opacity(isEnabled ? 1 : 0.75)
            .animation(.easeOut(duration: 0.08), value: pressed)
    }
}

/// The slab behind a chunky button or tile.
struct ChunkySlab: View {
    var color: Color
    var radius: CGFloat = 13
    var lip: CGFloat = 4
    var isPressed = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            // The lip.
            shape.fill(GameUI.Palette.edge).offset(y: isPressed ? 1 : lip)
            shape.fill(color)
            // A darker foot and a lighter top, for the molded look.
            shape.fill(LinearGradient(colors: [.white.opacity(0.38), .white.opacity(0.0), .black.opacity(0.16)],
                                      startPoint: .top, endPoint: .bottom))
            shape.inset(by: 3).trim(from: 0.52, to: 0.98).stroke(.white.opacity(0.35), lineWidth: 2)
            shape.strokeBorder(GameUI.Palette.edge, lineWidth: 2.5)
        }
    }
}

/// A square button with a big picture and a short word under it, for the
/// corners of the hive screen ("Build", "Today").
struct TileButton<Icon: View>: View {
    var title: Text?
    var color: Color = GameUI.Palette.honey
    var side: CGFloat = 68
    /// A red count in the corner, when above zero.
    var badge: Int = 0
    var action: () -> Void
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                icon().frame(maxWidth: .infinity, maxHeight: .infinity)
                if let title {
                    title.font(GameUI.font(side * 0.2)).foregroundStyle(.white).gameOutline()
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .padding(6)
            .frame(width: side, height: side)
        }
        .buttonStyle(TileStyle(color: color))
        .overlay(alignment: .topTrailing) {
            if badge > 0 { CountBadge(count: badge).offset(x: 6, y: -6) }
        }
    }
}

struct TileStyle: ButtonStyle {
    var color: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background { ChunkySlab(color: isEnabled ? color : GameUI.Palette.gray, radius: 14, lip: 5, isPressed: configuration.isPressed) }
            .offset(y: configuration.isPressed ? 4 : 0)
            .padding(.bottom, 5)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// The red dot with a number.
struct CountBadge: View {
    var count: Int

    var body: some View {
        Text(verbatim: "\(count)")
            .font(GameUI.font(13))
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .frame(minWidth: 22, minHeight: 22)
            .background(Capsule().fill(GameUI.Palette.red))
            .overlay(Capsule().strokeBorder(.white, lineWidth: 2))
            .accessibilityLabel(Text("\(count) new"))
    }
}

// MARK: Numbers

/// "+40" with a resource's symbol, in place of a sentence. `Amount(.nectar, 40)`.
struct Amount: View {
    var resource: Art.Resource
    var value: Double
    /// Show a plus sign in front (a reward). False shows the bare number (a price).
    var isGain = true
    var size: CGFloat = 16
    /// White with a dark edge, for use over the world or on a button. False: plain ink.
    var isOutlined = false

    init(_ resource: Art.Resource, _ value: Double, isGain: Bool = true, size: CGFloat = 16, isOutlined: Bool = false) {
        self.resource = resource
        self.value = value
        self.isGain = isGain
        self.size = size
        self.isOutlined = isOutlined
    }

    var body: some View {
        HStack(spacing: size * 0.2) {
            if isOutlined {
                Text(verbatim: label).font(GameUI.font(size)).foregroundStyle(.white).gameOutline()
            } else {
                Text(verbatim: label).font(GameUI.font(size))
            }
            ResourceIcon(resource: resource, size: size * 1.1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(label) \(resource.name)"))
    }

    private var label: String { (isGain ? "+" : "") + GameUI.whole(value) }
}

/// A build time or countdown: "5m", "3h 20m", "1d 2h".
enum GameTime {
    static func short(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        if s < 60 { return "\(s)s" }
        let m = s / 60
        if m < 60 { return s % 60 == 0 || m >= 10 ? "\(m)m" : "\(m)m \(s % 60)s" }
        let h = m / 60
        if h < 24 { return m % 60 == 0 ? "\(h)h" : "\(h)h \(m % 60)m" }
        let d = h / 24
        return h % 24 == 0 ? "\(d)d" : "\(d)d \(h % 24)h"
    }
}

// MARK: Bars

/// A resource as a filled bar with its number, and its symbol on the right end.
/// The hive screen stacks these at the top right.
struct ResourceBar: View {
    var resource: Art.Resource
    var value: Double
    /// Nil for things without a limit (royal jelly): no fill, just the number.
    var cap: Double?
    var width: CGFloat = 132

    var body: some View {
        let height: CGFloat = 24
        HStack(spacing: 0) {
            ZStack(alignment: .trailing) {
                Capsule().fill(GameUI.Palette.track)
                if let cap, cap > 0 {
                    GeometryReader { proxy in
                        let share = min(1, max(0, value / cap))
                        // The icon lies over the right end, so the fill starts at its left edge:
                        // even a little of something shows.
                        let hidden = height * 0.8
                        HStack(spacing: 0) {
                            Spacer(minLength: 0)
                            Capsule()
                                .fill(LinearGradient(colors: [resource.color.opacity(0.95), resource.color], startPoint: .top, endPoint: .bottom))
                                .frame(width: share > 0 ? hidden + max(5, (proxy.size.width - hidden) * share) : 0)
                        }
                    }
                    .padding(2.5)
                }
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(verbatim: GameUI.whole(value)).font(GameUI.font(15))
                    // How much there is room for: something to fill.
                    if let cap, cap > 0 { Text(verbatim: "/\(GameUI.whole(cap))").font(GameUI.font(11)).opacity(0.85) }
                }
                    .foregroundStyle(.white)
                    .gameOutline()
                    .padding(.leading, 8)
                    .padding(.trailing, height * 1.1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: width, height: height)
            .overlay(Capsule().strokeBorder(GameUI.Palette.edge, lineWidth: 2))
        }
        .overlay(alignment: .trailing) {
            ResourceIcon(resource: resource, size: height * 1.25)
                .shadow(color: GameUI.Palette.edge.opacity(0.6), radius: 0, x: 0, y: 1.5)
                .offset(x: height * 0.35)
        }
        .padding(.trailing, height * 0.35)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: resource.name))
        .accessibilityValue(cap.map { Text(verbatim: "\(GameUI.whole(value)) of \(GameUI.whole($0))") } ?? Text(verbatim: GameUI.whole(value)))
    }
}

/// A plain progress bar with a dark edge: build timers, the journal's steps.
struct GameProgressBar: View {
    /// 0...1.
    var share: Double
    var color: Color = GameUI.Palette.green
    var height: CGFloat = 14

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(GameUI.Palette.track)
                Capsule().fill(color)
                    .frame(width: max(height * 0.6, (proxy.size.width - 4) * min(1, max(0, share))))
                    .padding(2)
            }
        }
        .frame(height: height)
        .overlay(Capsule().strokeBorder(GameUI.Palette.edge, lineWidth: 2))
        .accessibilityHidden(true)
    }
}

// MARK: Confirming

/// The game's own "are you sure?": a panel over the dimmed screen with two buttons.
private struct GameConfirm: ViewModifier {
    @Binding var isPresented: Bool
    let title: Text
    let message: Text?
    let confirm: Text
    let confirmColor: Color
    let cancel: Text
    let action: () -> Void

    func body(content: Content) -> some View {
        content.overlay {
            ZStack {
                if isPresented {
                    Color.black.opacity(0.5)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { isPresented = false }
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    panel
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: isPresented)
        }
    }

    private var panel: some View {
        VStack(spacing: 14) {
            title
                .font(GameUI.font(22))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if let message {
                message
                    .font(GameUI.font(16, weight: .semibold))
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 12) {
                Button { isPresented = false } label: { cancel }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.gray, size: .large, isWide: true))
                Button {
                    isPresented = false
                    action()
                } label: { confirm }
                    .buttonStyle(ChunkyButtonStyle(color: confirmColor, size: .large, isWide: true))
            }
        }
        .gamePanel()
        .frame(maxWidth: 380)
        .padding(16)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { isPresented = false }
    }
}

extension View {
    /// Asks before something that can't be undone, in the game's style. Put it on the whole
    /// screen, since it covers the view it is on. A tap beside the panel means no.
    func gameConfirm(isPresented: Binding<Bool>, title: Text, message: Text? = nil, confirm: Text,
                     confirmColor: Color = GameUI.Palette.green, cancel: Text = Text("Not yet"),
                     action: @escaping () -> Void) -> some View {
        modifier(GameConfirm(isPresented: isPresented, title: title, message: message, confirm: confirm,
                             confirmColor: confirmColor, cancel: cancel, action: action))
    }
}

// MARK: Panels

extension View {
    /// The brown strip behind a title, with its dark line, out to the sides of the screen.
    func gameStrip() -> some View {
        self
            .background(alignment: .bottom) {
                Rectangle().fill(GameUI.Palette.edge).frame(height: 2.5).ignoresSafeArea(edges: .horizontal)
            }
            .background {
                LinearGradient(colors: [GameUI.Palette.header.opacity(0.92), GameUI.Palette.header], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea(edges: [.top, .horizontal])
            }
    }
}

/// For rows that are one big button: it dims while pressed, but not when it is off.
struct GameRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Two columns of cards that share the width.
enum GameColumns {
    static let two = Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 2)
}

/// Whether the keyboard is up. In landscape it leaves so little room that bars make way for it.
@MainActor
final class KeyboardWatch: ObservableObject {
    static let shared = KeyboardWatch()
    @Published private(set) var isUp = false

    private init() {
        let center = NotificationCenter.default
        center.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.isUp = true }
        }
        center.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.isUp = false }
        }
    }
}

/// The brown strip at the top of a sheet or panel, with a white title and an optional close button.
struct GameHeader: View {
    var title: Text
    var onClose: (() -> Void)?

    var body: some View {
        ZStack {
            title.font(GameUI.font(20)).foregroundStyle(.white).gameOutline()
                .lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, 52)
            if let onClose {
                HStack {
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark").font(.system(size: 14, weight: .black))
                    }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.red, size: .small))
                    .accessibilityLabel(Text("Close"))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .gameStrip()
    }
}

/// A small dark capsule for one fact over the world: a level, a count, a timer.
struct GameChip<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: 4) { content() }
            .font(GameUI.font(14))
            .foregroundStyle(.white)
            .gameOutline()
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(GameUI.Palette.track))
            .overlay(Capsule().strokeBorder(GameUI.Palette.edge, lineWidth: 2))
    }
}

/// The backdrop of the list screens (Today, Journal): warm wax, light or dark.
struct GameBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        (scheme == .dark ? Art.combDark : Color(red: 0.96, green: 0.87, blue: 0.64))
            .ignoresSafeArea()
    }
}
