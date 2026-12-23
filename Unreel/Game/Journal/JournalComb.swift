import SwiftUI

/// A hexagon standing on its point, filling its frame.
struct CombCellShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.25))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.75))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.75))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.25))
        path.closeSubpath()
        return path
    }
}

/// The honeycomb wall: one cell a day, capped with honey once its entry is sealed.
struct JournalComb: View {
    let days: [String]
    let sealed: Set<String>
    let today: String
    let onOpen: (String) -> Void

    private let columns = 7
    /// Height of a regular hexagon standing on its point, for a width of 1.
    private let tall: CGFloat = 1.1547

    private var rows: Int { max(1, (days.count + columns - 1) / columns) }
    /// The wall's size in cell widths. Every other row is moved over by half a cell.
    private var unitsWide: CGFloat { CGFloat(columns) + 0.5 }
    private var unitsHigh: CGFloat { tall * (1 + 0.75 * CGFloat(rows - 1)) }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width / unitsWide
            let height = width * tall
            ZStack {
                ForEach(Array(days.enumerated()), id: \.element) { index, day in
                    let row = index / columns
                    let column = index % columns
                    let shift: CGFloat = row % 2 == 1 ? 1 : 0.5
                    cell(day, number: index + 1)
                        .frame(width: max(0, width - 4), height: max(0, height - 4))
                        .position(x: (CGFloat(column) + shift) * width,
                                  y: height / 2 + CGFloat(row) * height * 0.75)
                }
            }
        }
        .aspectRatio(unitsWide / unitsHigh, contentMode: .fit)
    }

    @ViewBuilder private func cell(_ day: String, number: Int) -> some View {
        let isToday = day == today
        if sealed.contains(day) {
            Button { onOpen(day) } label: {
                ZStack {
                    CombCellShape().fill(TaskStyle.accent)
                    // The wax cap.
                    CombCellShape().fill(Color.white.opacity(0.22)).padding(5)
                    if isToday { CombCellShape().stroke(Color.primary, lineWidth: 2.5) }
                    numberText(number).foregroundStyle(Art.ink)
                }
                .contentShape(CombCellShape())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("\(JournalDates.title(day)), journal written"))
            .accessibilityHint(Text("Opens this day's entry"))
        } else {
            ZStack {
                CombCellShape()
                    .stroke(isToday ? Color.primary : TaskStyle.accent.opacity(day > today ? 0.25 : 0.55),
                            lineWidth: isToday ? 2.5 : 1.5)
                numberText(number)
                    .foregroundStyle(isToday ? Color.primary : Color.secondary)
                    .opacity(day > today ? 0.5 : 1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isToday ? Text("Today, no entry yet") : Text("\(JournalDates.title(day)), no entry"))
        }
    }

    private func numberText(_ number: Int) -> some View {
        Text("\(number)")
            .font(.footnote.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(4)
    }
}
