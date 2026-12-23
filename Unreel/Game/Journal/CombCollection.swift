import SwiftUI

// The Journal Comb's collection: a frame for every month whose comb was filled.

extension Season {
    var color: Color {
        switch self {
        case .winter: return Color(red: 0.66, green: 0.84, blue: 0.95)
        case .spring: return Color(red: 0.52, green: 0.78, blue: 0.38)
        case .summer: return Color(red: 0.98, green: 0.76, blue: 0.24)
        case .autumn: return Color(red: 0.80, green: 0.36, blue: 0.14)
        }
    }

    var name: String {
        switch self {
        case .winter: return String(localized: "Winter")
        case .spring: return String(localized: "Spring")
        case .summer: return String(localized: "Summer")
        case .autumn: return String(localized: "Autumn")
        }
    }
}

/// The sizes and wood colors shared by a frame and its empty outline.
private enum FrameStyle {
    static let wood = Color(red: 0.55, green: 0.34, blue: 0.16)
    static let woodLight = Color(red: 0.76, green: 0.53, blue: 0.29)

    static func height(_ size: CGFloat) -> CGFloat { size * 0.8 }
    static func shape(_ size: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
    }
}

/// A full month kept as a small wooden frame of comb, in the color of its season.
struct CombFrameView: View {
    let frame: CombFrame
    let size: CGFloat

    private var cellWidth: CGFloat { size * 0.17 }
    /// Height of a regular hexagon standing on its point.
    private var cellHeight: CGFloat { cellWidth * 1.1547 }
    private var gap: CGFloat { size * 0.02 }

    var body: some View {
        let season = Season.of(month: frame.month)
        ZStack {
            FrameStyle.shape(size).fill(Art.comb)
            VStack(spacing: gap - cellHeight * 0.25) {
                cells(4, season.color)
                cells(3, season.color)
                cells(4, season.color)
            }
            FrameStyle.shape(size).strokeBorder(FrameStyle.wood, lineWidth: size * 0.08)
            // Light catching the edge of the wood.
            FrameStyle.shape(size).strokeBorder(FrameStyle.woodLight, lineWidth: size * 0.025)
        }
        .frame(width: size, height: FrameStyle.height(size))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(JournalDates.monthTitle(frame.month)), frame earned"))
    }

    private func cells(_ count: Int, _ color: Color) -> some View {
        HStack(spacing: gap) {
            ForEach(0..<count, id: \.self) { _ in
                CombCellShape()
                    .fill(color)
                    .frame(width: cellWidth, height: cellHeight)
            }
        }
    }
}

/// The frames of every month since the hive began, newest first.
struct CombShelf: View {
    @EnvironmentObject var game: GameStore
    /// The first month there can be an entry in, as "2026-12".
    let firstMonth: String
    let onOpenMonth: (String) -> Void

    private let size: CGFloat = 72

    var body: some View {
        let frames = game.state.combFrames
        let months = Array(JournalDates.months(from: firstMonth, to: String(game.today.prefix(7))).reversed())
        JournalCard {
            Text("Frames").font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(months, id: \.self) { month in
                        Button { onOpenMonth(month) } label: {
                            if let frame = frames.first(where: { $0.month == month }) {
                                earned(frame)
                            } else {
                                empty(month)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func earned(_ frame: CombFrame) -> some View {
        VStack(spacing: 6) {
            CombFrameView(frame: frame, size: size)
            caption(JournalDates.shortMonthTitle(frame.month))
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(JournalDates.monthTitle(frame.month)), frame earned"))
    }

    private func empty(_ month: String) -> some View {
        let progress = game.state.combProgress(month: month)
        let title = JournalDates.monthTitle(month)
        return VStack(spacing: 6) {
            ZStack {
                FrameStyle.shape(size).strokeBorder(FrameStyle.wood, lineWidth: 2)
                caption(JournalDates.shortMonthTitle(month)).padding(.horizontal, 6)
            }
            .frame(width: size, height: FrameStyle.height(size))
            .opacity(0.5)
            caption(progress.canEarn ? "\(progress.sealed)/\(progress.needed)" : "–")
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(progress.canEarn
                            ? Text("\(title), \(progress.sealed) of \(progress.needed) cells")
                            : Text("\(title), no frame"))
    }

    private func caption(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: size)
    }
}

/// Shown at the top of the Journal when a month's comb has just been filled.
struct NewFrameBanner: View {
    @EnvironmentObject var game: GameStore
    let frame: CombFrame

    var body: some View {
        JournalCard {
            HStack(spacing: 14) {
                CombFrameView(frame: frame, size: 72)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(JournalDates.monthName(frame.month)) comb complete").font(.headline)
                    HStack(spacing: 4) {
                        Text(verbatim: "+\(frame.royalJelly)").font(.headline).monospacedDigit()
                        ResourceIcon(resource: .royalJelly)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("+\(frame.royalJelly) \(Art.Resource.royalJelly.name)"))
                }
                Spacer(minLength: 8)
                Button("OK") {
                    withAnimation { game.markCombFramesSeen() }
                }
                .buttonStyle(HoneyButtonStyle())
                .frame(width: 84)
            }
        }
    }
}
