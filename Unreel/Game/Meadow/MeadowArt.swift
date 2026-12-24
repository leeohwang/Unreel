import SwiftUI

extension Flower {
    /// The color of its petals.
    var color: Color {
        switch self {
        case .dandelion: return Color(red: 1.00, green: 0.84, blue: 0.16)
        case .clover: return Color(red: 0.95, green: 0.62, blue: 0.78)
        case .lavender: return Color(red: 0.62, green: 0.50, blue: 0.92)
        case .sunflower: return Color(red: 1.00, green: 0.66, blue: 0.10)
        case .borage: return Color(red: 0.27, green: 0.45, blue: 0.93)
        case .heather: return Color(red: 0.78, green: 0.32, blue: 0.62)
        case .goldenrod: return Color(red: 0.86, green: 0.62, blue: 0.08)
        case .linden: return Color(red: 0.93, green: 0.95, blue: 0.62)
        case .apple: return Color(red: 1.00, green: 0.86, blue: 0.89)
        case .blackberry: return Color(red: 0.98, green: 0.97, blue: 0.98)
        case .phacelia: return Color(red: 0.52, green: 0.66, blue: 0.98)
        case .thyme: return Color(red: 0.86, green: 0.48, blue: 0.90)
        }
    }

    /// The color of its middle.
    var centerColor: Color {
        switch self {
        case .sunflower: return Color(red: 0.42, green: 0.24, blue: 0.10)
        case .borage, .phacelia: return Color(red: 0.20, green: 0.16, blue: 0.36)
        case .dandelion, .goldenrod: return Color(red: 0.90, green: 0.52, blue: 0.06)
        case .blackberry, .linden: return Color(red: 0.66, green: 0.72, blue: 0.24)
        default: return Color(red: 1.00, green: 0.82, blue: 0.28)
        }
    }

    var petalCount: Int {
        switch self {
        case .dandelion, .sunflower: return 12
        case .goldenrod, .clover: return 9
        case .heather, .thyme: return 4
        case .lavender, .phacelia: return 6
        default: return 5
        }
    }

    /// Final art with this name in the asset catalog replaces the drawn flower.
    var imageName: String { "flower-\(rawValue)" }
}

/// A flower seen from above: final art if present, otherwise petals around a middle.
struct FlowerIcon: View {
    let flower: Flower
    var size: CGFloat = 24

    var body: some View {
        picture
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var picture: some View {
        if Art.hasImage(flower.imageName) {
            Image(flower.imageName).resizable().scaledToFit()
        } else {
            drawing
        }
    }

    private var drawing: some View {
        let petals: Int = flower.petalCount
        let color: Color = flower.color
        let middle: Color = flower.centerColor
        return Canvas { context, area in
            // Drawn on a 24 x 24 grid with the origin in the middle.
            context.translateBy(x: area.width / 2, y: area.height / 2)
            context.scaleBy(x: area.width / 24, y: area.height / 24)
            let width: CGFloat = min(9, 40 / CGFloat(petals))
            let petal = Path(ellipseIn: CGRect(x: -width / 2, y: -11.2, width: width, height: 9.5))
            for i in 0..<petals {
                var turned = context
                turned.rotate(by: .degrees(360 * Double(i) / Double(petals)))
                turned.fill(petal, with: .color(color))
                turned.stroke(petal, with: .color(Art.ink.opacity(0.55)), lineWidth: 0.8)
            }
            let eye = Path(ellipseIn: CGRect(x: -3.8, y: -3.8, width: 7.6, height: 7.6))
            context.fill(eye, with: .color(middle))
            context.stroke(eye, with: .color(Art.ink.opacity(0.7)), lineWidth: 0.8)
        }
    }
}

/// How the meadow writes distances.
enum MeadowFormat {
    /// "850 m" under a kilometer, "1.2 km" from there on.
    static func distance(_ metres: Double) -> String {
        if metres < 1000 {
            let whole: String = Int(metres.rounded()).formatted()
            return String(localized: "\(whole) m")
        }
        let km: String = (metres / 1000).formatted(.number.precision(.fractionLength(1)))
        return String(localized: "\(km) km")
    }
}

/// Turns compass bearings and distances into points on a square map.
struct MeadowPlot {
    let side: CGFloat

    func radius(_ metres: Double) -> CGFloat { CGFloat(metres / 3000) * side / 2 * 0.82 }

    /// Closer in than this, a flower would cover the hive in the middle.
    static let clearOfHive: CGFloat = 26

    /// Where a patch's flower is drawn: its true direction, and its distance unless that is under the hive.
    func spot(_ patch: FlowerPatch) -> CGPoint {
        point(bearing: patch.bearing, radius: max(radius(patch.distance), MeadowPlot.clearOfHive))
    }

    func point(bearing: Double, distance: Double) -> CGPoint { point(bearing: bearing, radius: radius(distance)) }

    func point(bearing: Double, radius: CGFloat) -> CGPoint {
        let turn: Double = bearing * Double.pi / 180
        return CGPoint(x: side / 2 + radius * CGFloat(sin(turn)), y: side / 2 - radius * CGFloat(cos(turn)))
    }
}

/// The meadow from above, with the hive in the middle and north at the top.
struct MeadowMap: View {
    /// Only patches the hive knows about.
    let patches: [FlowerPatch]
    let sunBearing: Double?
    var highlighted: Set<UUID> = []
    var selected: UUID? = nil
    var dimOthers: Bool = false
    var onTap: ((FlowerPatch) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            layers(MeadowPlot(side: min(geo.size.width, geo.size.height)))
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func layers(_ plot: MeadowPlot) -> some View {
        ZStack {
            ground(plot)
            north(plot)
            sun(plot)
            hive.position(x: plot.side / 2, y: plot.side / 2)
                // Over the flowers, but a tap goes through to them.
                .zIndex(2)
                .allowsHitTesting(false)
            // Keyed by place in the list, so a marker stays put while the game refreshes.
            ForEach(Array(patches.enumerated()), id: \.offset) { item in
                marker(item.element)
                    .position(plot.spot(item.element))
                    .zIndex(highlighted.contains(item.element.id) || selected == item.element.id ? 1 : 0)
            }
        }
        .frame(width: plot.side, height: plot.side)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color(red: 0.32, green: 0.50, blue: 0.22), lineWidth: 3))
    }

    // MARK: The ground

    private func ground(_ plot: MeadowPlot) -> some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.66, green: 0.84, blue: 0.46), Color(red: 0.50, green: 0.73, blue: 0.36)],
                           startPoint: .top, endPoint: .bottom)
            ForEach(1..<4, id: \.self) { km in
                ring(km, plot)
            }
        }
        .accessibilityHidden(true)
    }

    private func ring(_ km: Int, _ plot: MeadowPlot) -> some View {
        let radius: CGFloat = plot.radius(Double(km) * 1000)
        let spot: CGPoint = emptiestSpot(on: radius, plot)
        return ZStack {
            Circle()
                .stroke(Color.white.opacity(0.45), lineWidth: 1)
                .frame(width: radius * 2, height: radius * 2)
                .position(x: plot.side / 2, y: plot.side / 2)
            Text("\(km) km")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Art.ink.opacity(0.75))
                .padding(.horizontal, 3)
                .background(Color(red: 0.62, green: 0.81, blue: 0.43), in: Capsule())
                .position(spot)
        }
    }

    /// The place on a ring farthest from every flower, the sun and the N, so nothing covers its distance.
    private func emptiestSpot(on radius: CGFloat, _ plot: MeadowPlot) -> CGPoint {
        var taken: [CGPoint] = patches.map { plot.spot($0) }
        taken.append(plot.point(bearing: 0, radius: plot.side / 2))
        if let sunBearing { taken.append(sunSpot(sunBearing, plot)) }
        func room(_ spot: CGPoint) -> CGFloat { taken.map { hypot($0.x - spot.x, $0.y - spot.y) }.min() ?? 0 }
        let spots: [CGPoint] = stride(from: 180.0, to: 540.0, by: 10).map { plot.point(bearing: $0, radius: radius) }
        return spots.max { room($0) < room($1) } ?? plot.point(bearing: 180, radius: radius)
    }

    /// Inside the edge, so the sun is never cut off on a small map.
    private func sunSpot(_ bearing: Double, _ plot: MeadowPlot) -> CGPoint {
        plot.point(bearing: bearing, radius: min(plot.side / 2 * 0.91, plot.side / 2 - 18))
    }

    private func north(_ plot: MeadowPlot) -> some View {
        // Makes room when the sun stands in the north, at night.
        let isCrowded: Bool = sunBearing.map { Compass.gap($0, 0) < 12 } ?? false
        return Text("N")
            .font(.system(size: 12, weight: .heavy, design: .rounded))
            .foregroundStyle(Art.ink)
            .position(x: plot.side / 2 - (isCrowded ? 26 : 0), y: 13)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func sun(_ plot: MeadowPlot) -> some View {
        if let sunBearing {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Color.yellow)
                .shadow(color: Art.ink.opacity(0.6), radius: 1.5)
                .accessibilityLabel(Text("Sun, \(Compass.word(for: sunBearing))"))
                .position(sunSpot(sunBearing, plot))
        }
    }

    private var hive: some View {
        HexShape()
            .fill(Art.Resource.honey.color)
            .overlay(HexShape().stroke(Art.ink, lineWidth: 2))
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
    }

    // MARK: Patches

    @ViewBuilder
    private func marker(_ patch: FlowerPatch) -> some View {
        let isDimmed: Bool = dimOthers && !highlighted.contains(patch.id)
        if isDimmed {
            picture(patch)
                .opacity(0.35)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        } else if let onTap {
            Button {
                onTap(patch)
            } label: {
                picture(patch)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label(patch))
            .accessibilityAddTraits(selected == patch.id ? AccessibilityTraits.isSelected : AccessibilityTraits())
        } else {
            picture(patch)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label(patch))
        }
    }

    private func picture(_ patch: FlowerPatch) -> some View {
        let isLit: Bool = highlighted.contains(patch.id)
        let isPicked: Bool = selected == patch.id
        let ringColor: Color = isPicked ? Art.Resource.honey.color : Color.white
        let ringWidth: CGFloat = isPicked ? 5 : (isLit ? 2.5 : 0)
        return FlowerIcon(flower: patch.flower, size: isLit ? 32 : 28)
            .padding(5)
            .background(Circle().fill(Color.white.opacity(isLit || isPicked ? 0.35 : 0)))
            .overlay(Circle().strokeBorder(ringColor, lineWidth: ringWidth).opacity(ringWidth > 0 ? 1 : 0))
            .frame(width: isLit ? 52 : 44, height: isLit ? 52 : 44)
            .contentShape(Circle())
    }

    private func label(_ patch: FlowerPatch) -> Text {
        Text(verbatim: "\(patch.flower.name), \(patch.direction), \(MeadowFormat.distance(patch.distance))")
    }
}
