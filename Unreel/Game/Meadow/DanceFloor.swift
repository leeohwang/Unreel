import SwiftUI

/// Where the dancer is at any moment: a waggle run through the middle, a loop back on the
/// right, the run again, a loop back on the left, and so on.
///
/// Points are in unit coordinates (0...1, y down). Angles are degrees clockwise from straight up.
struct DancePath {
    /// The true direction of the run.
    let angle: Double
    /// How far a run may stray from it, either way.
    let wobble: Double
    let runSeconds: Double
    let loopSeconds: Double
    let runLength: Double
    let seed: UInt64

    static let wagglesPerSecond: Double = 13

    init(dance: Dance, patch: FlowerPatch, tempo: Double) {
        let speed: Double = max(0.1, tempo)
        let longest: Double = Balance.patchDistance.upperBound / 1000 * Balance.waggleSecondsPerKm
        angle = Compass.normalize(patch.bearing - dance.sunBearing)
        wobble = dance.wobble
        runSeconds = patch.waggleSeconds / speed
        loopSeconds = 1.1 / speed
        // From the distance alone, so a quick dancer's runs are no shorter than a slow one's.
        runLength = 0.46 * patch.waggleSeconds / longest
        seed = dance.startedAt.timeIntervalSinceReferenceDate.bitPattern
    }

    /// The direction of one run. The same run always gets the same answer.
    func runAngle(_ run: Int) -> Double {
        var rng = SplitMix(seed: seed ^ (UInt64(max(0, run)) &* 0xD1342543DE82EF95))
        return angle + (rng.unit() * 2 - 1) * wobble
    }

    func pose(at t: Double) -> (point: CGPoint, heading: Double, waggling: Bool) {
        let time: Double = max(0, t)
        let lap: Double = runSeconds + loopSeconds
        let run: Int = Int(time / lap)
        let inLap: Double = time - Double(run) * lap
        if inLap < runSeconds {
            return runPose(run, share: inLap / runSeconds, time: inLap)
        }
        return loopPose(run, share: min(1, (inLap - runSeconds) / loopSeconds))
    }

    // MARK: The run

    private func runPose(_ run: Int, share: Double, time: Double) -> (point: CGPoint, heading: Double, waggling: Bool) {
        let degrees: Double = runAngle(run)
        let forward: CGVector = DancePath.forward(degrees)
        let right: CGVector = DancePath.right(degrees)
        let swing: Double = sin(time * DancePath.wagglesPerSecond * 2 * Double.pi)
        let middle = CGPoint(x: 0.5, y: 0.5)
        let along: CGPoint = DancePath.move(middle, forward, (share - 0.5) * runLength)
        return (DancePath.move(along, right, swing * 0.010), degrees + swing * 9, true)
    }

    // MARK: The way back

    /// Two smooth curves: from the end of this run round to the side, then round to the start of the next.
    private func loopPose(_ run: Int, share: Double) -> (point: CGPoint, heading: Double, waggling: Bool) {
        let from: Double = runAngle(run)
        let to: Double = runAngle(run + 1)
        let side: Double = run % 2 == 0 ? 1 : -1
        let middle = CGPoint(x: 0.5, y: 0.5)
        let reach: Double = 0.09 + 0.16 * runLength
        let width: Double = 0.16 + 0.20 * runLength

        let end: CGPoint = DancePath.move(middle, DancePath.forward(from), runLength / 2)
        let start: CGPoint = DancePath.move(middle, DancePath.forward(to), -runLength / 2)
        let halfway: Double = (from + to) / 2
        let back: CGVector = DancePath.forward(halfway)
        let outer: CGPoint = DancePath.move(middle, DancePath.right(halfway), side * width)

        if share < 0.5 {
            return DancePath.curve(end,
                                   DancePath.move(end, DancePath.forward(from), reach),
                                   DancePath.move(outer, back, reach),
                                   outer, at: share * 2)
        }
        return DancePath.curve(outer,
                               DancePath.move(outer, back, -reach),
                               DancePath.move(start, DancePath.forward(to), -reach),
                               start, at: share * 2 - 1)
    }

    /// A point on a Bezier curve, and which way a bee walking along it faces.
    private static func curve(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint,
                              at t: Double) -> (point: CGPoint, heading: Double, waggling: Bool) {
        let s: CGFloat = CGFloat(t)
        let r: CGFloat = 1 - s
        let wa: CGFloat = r * r * r
        let wb: CGFloat = 3 * r * r * s
        let wc: CGFloat = 3 * r * s * s
        let wd: CGFloat = s * s * s
        let x: CGFloat = wa * a.x + wb * b.x + wc * c.x + wd * d.x
        let y: CGFloat = wa * a.y + wb * b.y + wc * c.y + wd * d.y

        let va: CGFloat = r * r
        let vb: CGFloat = 2 * r * s
        let vc: CGFloat = s * s
        let dx: CGFloat = va * (b.x - a.x) + vb * (c.x - b.x) + vc * (d.x - c.x)
        let dy: CGFloat = va * (b.y - a.y) + vb * (c.y - b.y) + vc * (d.y - c.y)
        let heading: Double = atan2(Double(dx), Double(-dy)) * 180 / Double.pi
        return (CGPoint(x: x, y: y), heading, false)
    }

    // MARK: Directions

    static func forward(_ degrees: Double) -> CGVector {
        let turn: Double = degrees * Double.pi / 180
        return CGVector(dx: sin(turn), dy: -cos(turn))
    }

    private static func right(_ degrees: Double) -> CGVector { forward(degrees + 90) }

    static func move(_ point: CGPoint, _ way: CGVector, _ length: Double) -> CGPoint {
        CGPoint(x: point.x + way.dx * CGFloat(length), y: point.y + way.dy * CGFloat(length))
    }
}

/// A scout doing her waggle dance on the comb. Straight up means toward the sun.
struct DanceFloor: View {
    private let scout: String
    private let path: DancePath
    @State private var start: Date = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(dance: Dance, patch: FlowerPatch, tempo: Double) {
        scout = dance.scout
        path = DancePath(dance: dance, patch: patch, tempo: tempo)
    }

    var body: some View {
        GeometryReader { geo in
            floor(side: min(geo.size.width, geo.size.height))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: reading))
    }

    private func floor(side: CGFloat) -> some View {
        ZStack {
            CombBackdrop()
            Image(systemName: "sun.max.fill")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Color.yellow)
                .position(x: side / 2, y: 18)
            if reduceMotion {
                arrow(side: side)
            } else {
                TimelineView(.animation) { timeline in
                    dancer(at: timeline.date.timeIntervalSince(start), side: side)
                }
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Art.ink, lineWidth: 3))
    }

    // MARK: Moving

    private func dancer(at time: Double, side: CGFloat) -> some View {
        let pose = path.pose(at: time)
        return ZStack {
            trail(at: time)
            DancerIcon(size: side * 0.15)
                .rotationEffect(.degrees(pose.heading))
                .position(x: pose.point.x * side, y: pose.point.y * side)
        }
    }

    /// Dots where she waggled in the last half second, fading with age.
    private func trail(at time: Double) -> some View {
        let path: DancePath = self.path
        return Canvas { context, area in
            let count = 16
            for i in 1...count {
                let then: Double = time - Double(i) * 0.03
                guard then >= 0 else { break }
                let pose = path.pose(at: then)
                guard pose.waggling else { continue }
                let fade: Double = 1 - Double(i) / Double(count + 1)
                let center = CGPoint(x: pose.point.x * area.width, y: pose.point.y * area.height)
                let dot = CGRect(x: center.x - 3, y: center.y - 3, width: 6, height: 6)
                context.fill(Path(ellipseIn: dot), with: .color(Art.Resource.nectar.color.opacity(fade * 0.8)))
            }
        }
    }

    // MARK: Standing still

    /// With reduced motion: the true direction of the run, longer for a farther patch.
    private func arrow(side: CGFloat) -> some View {
        let path: DancePath = self.path
        return Canvas { context, area in
            let middle = CGPoint(x: 0.5, y: 0.5)
            let tip: CGPoint = DancePath.move(middle, DancePath.forward(path.angle), path.runLength * 0.8)
            let barbs: [Double] = [150, -150]
            func scaled(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * area.width, y: p.y * area.height) }
            var line = Path()
            line.move(to: scaled(middle))
            line.addLine(to: scaled(tip))
            for barb in barbs {
                line.move(to: scaled(tip))
                line.addLine(to: scaled(DancePath.move(tip, DancePath.forward(path.angle + barb), 0.05)))
            }
            context.stroke(line, with: .color(Art.Resource.nectar.color),
                           style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
        }
        .frame(width: side, height: side)
    }

    // MARK: In words

    private var reading: String {
        let signed: Double = path.angle > 180 ? path.angle - 360 : path.angle
        let degrees: Int = Int(abs(signed).rounded())
        let seconds: String = HiveFormat.number(path.runSeconds)
        if degrees < 3 {
            return String(localized: "\(scout)'s waggle runs point straight at the sun and last about \(seconds) seconds")
        }
        if degrees > 177 {
            return String(localized: "\(scout)'s waggle runs point straight away from the sun and last about \(seconds) seconds")
        }
        if signed > 0 {
            return String(localized: "\(scout)'s waggle runs point \(degrees) degrees to the right of the sun and last about \(seconds) seconds")
        }
        return String(localized: "\(scout)'s waggle runs point \(degrees) degrees to the left of the sun and last about \(seconds) seconds")
    }
}

/// Dark comb with a dashed line up to the sun.
private struct CombBackdrop: View {
    var body: some View {
        Canvas { context, area in
            guard area.width > 0, area.height > 0 else { return }
            let all = Path(CGRect(origin: .zero, size: area))
            context.fill(all, with: .color(Color(red: 0.36, green: 0.21, blue: 0.07)))
            let radius: CGFloat = area.width / 18
            let across: CGFloat = radius * 1.5
            let down: CGFloat = radius * 1.732
            var cells = Path()
            for column in 0...Int(area.width / across) + 1 {
                let shift: CGFloat = column % 2 == 0 ? 0 : down / 2
                for row in 0...Int(area.height / down) + 1 {
                    let center = CGPoint(x: CGFloat(column) * across, y: CGFloat(row) * down + shift)
                    cells.addPath(Path(HiveLayout.hexPath(center: center, radius: radius * 0.92)))
                }
            }
            context.fill(cells, with: .color(Color(red: 0.46, green: 0.28, blue: 0.09)))
            context.stroke(cells, with: .color(Color(red: 0.62, green: 0.40, blue: 0.14).opacity(0.5)), lineWidth: 1)

            var line = Path()
            line.move(to: CGPoint(x: area.width / 2, y: 34))
            line.addLine(to: CGPoint(x: area.width / 2, y: area.height - 10))
            context.stroke(line, with: .color(Color.yellow.opacity(0.4)),
                           style: StrokeStyle(lineWidth: 1.5, dash: [5, 6]))
        }
    }
}

/// A bee seen from above, facing up, so she looks right whichever way she turns.
private struct DancerIcon: View {
    let size: CGFloat
    private static let imageName = "bee-dancer"

    var body: some View {
        picture.frame(width: size, height: size)
    }

    @ViewBuilder
    private var picture: some View {
        if Art.hasImage(DancerIcon.imageName) {
            Image(DancerIcon.imageName).resizable().scaledToFit()
        } else {
            drawing
        }
    }

    private var drawing: some View {
        Canvas { context, area in
            // Drawn on a 24 x 24 grid.
            context.scaleBy(x: area.width / 24, y: area.height / 24)
            let ink = GraphicsContext.Shading.color(Art.ink)
            let abdomen = Path(ellipseIn: CGRect(x: 7.5, y: 10, width: 9, height: 13.5))
            context.fill(abdomen, with: .color(Color(red: 1, green: 0.76, blue: 0.2)))
            var stripes = context
            stripes.clip(to: abdomen)
            for y in [CGFloat(13.5), 17.5, 21.5] {
                stripes.fill(Path(CGRect(x: 6, y: y, width: 12, height: 2)), with: ink)
            }
            context.stroke(abdomen, with: ink, lineWidth: 1)
            let chest = Path(ellipseIn: CGRect(x: 8, y: 5.5, width: 8, height: 7))
            context.fill(chest, with: .color(Color(red: 0.96, green: 0.80, blue: 0.45)))
            context.stroke(chest, with: ink, lineWidth: 1)
            context.fill(Path(ellipseIn: CGRect(x: 8.8, y: 1.5, width: 6.4, height: 5)), with: ink)
            // Wings, folded back and out to the sides.
            for lean in [Double(40), -40] {
                var wing = context
                wing.translateBy(x: 12, y: 9)
                wing.rotate(by: .degrees(lean))
                let shape = Path(ellipseIn: CGRect(x: -2.6, y: 0.5, width: 5.2, height: 11.5))
                wing.fill(shape, with: .color(Color(red: 0.86, green: 0.94, blue: 1).opacity(0.75)))
                wing.stroke(shape, with: ink, lineWidth: 0.7)
            }
        }
    }
}
