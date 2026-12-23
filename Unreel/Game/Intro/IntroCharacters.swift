import SwiftUI

/// The names of the intro's pictures.
///
/// The characters below are placeholders drawn in code. To swap in final art, add images
/// with these names to Assets.xcassets (transparent background); no code changes:
///
///     intro-hunee-calm        Hunee, standing, at ease               600 x 652 px (@3x)
///     intro-hunee-alarmed     Hunee, startled, arms up               600 x 652 px
///     intro-buzzkill-taunt    Buzzkill, smug, looking to the left    600 x 652 px
///     intro-buzzkill-beaten   Buzzkill, dizzy, one wing bent         600 x 652 px
///     intro-arrow             an arrow pointing down, tip at the bottom   138 x 162 px
///     intro-hand              a pointing hand, fingertip at the top left  174 x 174 px
///
/// Hunee stands on the left and looks to the right; Buzzkill stands on the right.
enum IntroArt {
    static func imageName(_ speaker: IntroSpeaker) -> String {
        switch speaker {
        case .huneeCalm: return "intro-hunee-calm"
        case .huneeAlarmed: return "intro-hunee-alarmed"
        case .buzzkillTaunt: return "intro-buzzkill-taunt"
        case .buzzkillBeaten: return "intro-buzzkill-beaten"
        }
    }
    static let arrowName = "intro-arrow"
    static let handName = "intro-hand"
    // Looked up once, because the arrow is drawn again many times a second.
    static let hasArrow = Art.hasImage(arrowName)
    static let hasHand = Art.hasImage(handName)
}

/// Hunee or Buzzkill, in one of their poses.
struct IntroCharacter: View {
    let speaker: IntroSpeaker

    var body: some View {
        if Art.hasImage(IntroArt.imageName(speaker)) {
            Image(IntroArt.imageName(speaker)).resizable().scaledToFit()
        } else {
            Canvas { context, size in
                // Drawn on a 200 x 217 grid.
                let scale = min(size.width / 200, size.height / 217)
                var pen = context
                pen.translateBy(x: (size.width - 200 * scale) / 2, y: size.height - 217 * scale)
                pen.scaleBy(x: scale, y: scale)
                switch speaker {
                case .huneeCalm: IntroDrawing.hunee(pen, isAlarmed: false)
                case .huneeAlarmed: IntroDrawing.hunee(pen, isAlarmed: true)
                case .buzzkillTaunt: IntroDrawing.buzzkill(pen, isBeaten: false)
                case .buzzkillBeaten: IntroDrawing.buzzkill(pen, isBeaten: true)
                }
            }
        }
    }
}

/// The placeholder drawings.
enum IntroDrawing {
    private static let ink = Color(red: 0.23, green: 0.15, blue: 0.06)
    private static let gold = Color(red: 1.0, green: 0.77, blue: 0.24)
    private static let fuzz = Color(red: 0.99, green: 0.91, blue: 0.70)
    private static let wing = Color(red: 0.83, green: 0.93, blue: 1.0)
    private static let leather = Color(red: 0.60, green: 0.36, blue: 0.18)

    private static func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    private static func line(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() { path.addLine(to: point) }
        return path
    }

    private static func curve(_ x0: CGFloat, _ y0: CGFloat, _ cx: CGFloat, _ cy: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x0, y: y0))
        path.addQuadCurve(to: CGPoint(x: x1, y: y1), control: CGPoint(x: cx, y: cy))
        return path
    }

    private static func shape(_ pen: GraphicsContext, _ path: Path, _ color: Color, outline: CGFloat = 3.5) {
        pen.fill(path, with: .color(color))
        pen.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: outline, lineCap: .round, lineJoin: .round))
    }

    private static func trace(_ pen: GraphicsContext, _ path: Path, _ width: CGFloat, _ color: Color = ink) {
        pen.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    /// An oval turned around its own middle.
    private static func turned(_ pen: GraphicsContext, _ x: CGFloat, _ y: CGFloat, degrees: Double,
                               _ draw: (GraphicsContext) -> Void) {
        var copy = pen
        copy.translateBy(x: x, y: y)
        copy.rotate(by: .degrees(degrees))
        draw(copy)
    }

    // MARK: Hunee

    /// A round old forager with a fuzzy collar, spectacles, grey brows and a pollen satchel.
    static func hunee(_ pen: GraphicsContext, isAlarmed: Bool) {
        // Wings, behind everything.
        for (x, y, turn, long) in [(50, 122, -52, 34), (52, 146, -84, 27)] as [(CGFloat, CGFloat, Double, CGFloat)] {
            turned(pen, x, y, degrees: isAlarmed ? turn + 18 : turn) { shape($0, oval(0, -long * 0.6, long * 0.46, long), wing, outline: 3) }
        }
        // Feet.
        for x in [CGFloat(80), 118] { shape(pen, oval(x, 209, 14, 6), ink, outline: 1) }

        // Body.
        let body = oval(98, 160, 52, 48)
        pen.fill(body, with: .color(gold))
        var inside = pen
        inside.clip(to: body)
        trace(inside, curve(40, 158, 98, 176, 156, 158), 13)
        trace(inside, curve(44, 186, 98, 206, 152, 186), 12)
        trace(pen, body, 3.5)

        // Satchel, full of pollen.
        trace(pen, curve(66, 122, 96, 150, 138, 172), 6, leather)
        for (x, y) in [(130, 166), (140, 163), (150, 167)] as [(CGFloat, CGFloat)] {
            shape(pen, oval(x, y, 7, 7), Color(red: 0.98, green: 0.82, blue: 0.25), outline: 2)
        }
        let bag = Path(roundedRect: CGRect(x: 121, y: 167, width: 38, height: 28), cornerRadius: 8)
        shape(pen, bag, leather, outline: 3)
        trace(pen, curve(122, 176, 140, 190, 158, 176), 2.5)

        // Arms.
        if isAlarmed {
            trace(pen, curve(54, 146, 24, 138, 20, 108), 7)
            trace(pen, curve(144, 146, 176, 138, 180, 108), 7)
        } else {
            trace(pen, curve(54, 150, 34, 164, 46, 182), 7)
            trace(pen, curve(143, 146, 170, 142, 176, 122), 7)
        }

        // Feelers.
        let tips: [(CGFloat, CGFloat, CGFloat, CGFloat)] = isAlarmed
            ? [(76, 34, 58, 6), (120, 34, 138, 6)] : [(76, 34, 52, 20), (120, 34, 148, 22)]
        for (x, y, tx, ty) in tips {
            trace(pen, curve(x, y, (x + tx) / 2, ty - 2, tx, ty), 4)
            pen.fill(oval(tx, ty, 5.5, 5.5), with: .color(ink))
        }

        // Head.
        shape(pen, oval(98, 76, 49, 45), gold)

        // The fuzzy collar, over the chin.
        let tufts = 11
        for i in 0..<tufts {
            let t = CGFloat(i) / CGFloat(tufts - 1)
            let x = 50 + t * 96
            shape(pen, oval(x, 112 + sin(t * .pi) * 14, 11, 10), fuzz, outline: 2.5)
        }
        for i in 0..<(tufts - 1) {
            let t = (CGFloat(i) + 0.5) / CGFloat(tufts - 1)
            pen.fill(oval(50 + t * 96, 111 + sin(t * .pi) * 13, 9, 7), with: .color(fuzz))
        }

        // Cheeks.
        for x in [CGFloat(62), 140] { pen.fill(oval(x, 91, 8, 5), with: .color(Color(red: 0.97, green: 0.55, blue: 0.35).opacity(0.6))) }

        // Eyes behind round spectacles.
        for x in [CGFloat(80), 122] {
            shape(pen, oval(x, 73, 18, 18), .white, outline: 1)
            let pupil = isAlarmed ? oval(x, 73, 4.5, 4.5) : oval(x + 3, 75, 7, 8.5)
            pen.fill(pupil, with: .color(ink))
            if !isAlarmed { pen.fill(oval(x + 5.5, 71.5, 2.5, 2.5), with: .color(.white)) }
            trace(pen, oval(x, 73, 18, 18), 4, Color(red: 0.55, green: 0.33, blue: 0.62))
        }
        trace(pen, curve(97, 71, 101, 67, 105, 71), 4, Color(red: 0.55, green: 0.33, blue: 0.62))

        // Grey brows.
        let grey = Color(red: 0.93, green: 0.90, blue: 0.86)
        for (x0, y0, x1, y1) in (isAlarmed ? [(66, 45, 88, 38), (136, 45, 114, 38)] : [(65, 52, 90, 48), (137, 50, 112, 48)])
            as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            let brow = curve(x0, y0, (x0 + x1) / 2, min(y0, y1) - 7, x1, y1)
            trace(pen, brow, 9)
            trace(pen, brow, 5, grey)
        }

        // Mouth.
        if isAlarmed {
            shape(pen, oval(101, 103, 8, 9), Color(red: 0.55, green: 0.16, blue: 0.12), outline: 3)
        } else {
            trace(pen, curve(88, 98, 102, 111, 116, 97), 4)
        }
    }

    // MARK: Buzzkill

    /// A lean wasp with a thin waist and a high opinion of himself. Looks to the left.
    static func buzzkill(_ pen: GraphicsContext, isBeaten: Bool) {
        let acid = Color(red: 0.98, green: 0.86, blue: 0.12)
        let coal = Color(red: 0.15, green: 0.14, blue: 0.17)
        let smoke = Color(red: 0.80, green: 0.83, blue: 0.90)

        // Narrow wings; one is bent after the fight.
        turned(pen, 128, 104, degrees: 48) { shape($0, oval(0, -40, 12, 44), smoke, outline: 3) }
        if isBeaten {
            turned(pen, 132, 112, degrees: 80) { shape($0, oval(0, -20, 11, 24), smoke, outline: 3) }
            turned(pen, 170, 106, degrees: 165) { shape($0, oval(0, -14, 9, 18), smoke, outline: 3) }
        } else {
            turned(pen, 132, 112, degrees: 76) { shape($0, oval(0, -36, 11, 40), smoke, outline: 3) }
        }

        // Legs.
        for (x, bend, foot) in [(104, 92, 84), (122, 122, 118)] as [(CGFloat, CGFloat, CGFloat)] {
            trace(pen, line([CGPoint(x: x, y: 140), CGPoint(x: bend, y: 176), CGPoint(x: foot, y: 210), CGPoint(x: foot - 12, y: 211)]), 5, coal)
        }

        // The long pointed abdomen, with its sting.
        var tail = Path()
        tail.move(to: CGPoint(x: 116, y: 142))
        tail.addCurve(to: CGPoint(x: 172, y: 204), control1: CGPoint(x: 158, y: 126), control2: CGPoint(x: 178, y: 168))
        tail.addCurve(to: CGPoint(x: 116, y: 142), control1: CGPoint(x: 140, y: 196), control2: CGPoint(x: 112, y: 172))
        tail.closeSubpath()
        trace(pen, line([CGPoint(x: 170, y: 200), CGPoint(x: 178, y: 214)]), 5, coal)
        pen.fill(tail, with: .color(acid))
        var inside = pen
        inside.clip(to: tail)
        for (x0, y0, x1, y1) in [(118, 172, 150, 130), (128, 190, 170, 146), (146, 206, 184, 170)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            trace(inside, curve(x0, y0, (x0 + x1) / 2 + 8, (y0 + y1) / 2 + 8, x1, y1), 9, coal)
        }
        trace(pen, tail, 3.5)

        // Chest: small, puffed up.
        shape(pen, oval(108, 122, 21, 25), coal)
        trace(pen, curve(92, 112, 106, 120, 124, 110), 5, acid)

        // Arms: folded on the hip and pointing, or hanging.
        if isBeaten {
            trace(pen, curve(92, 124, 74, 140, 80, 166), 5.5, coal)
            trace(pen, curve(122, 126, 134, 146, 122, 164), 5.5, coal)
        } else {
            trace(pen, line([CGPoint(x: 92, y: 118), CGPoint(x: 62, y: 134), CGPoint(x: 32, y: 118)]), 5.5, coal)
            trace(pen, line([CGPoint(x: 122, y: 118), CGPoint(x: 144, y: 134), CGPoint(x: 122, y: 146)]), 5.5, coal)
        }

        // Feelers: swept back, or limp.
        if isBeaten {
            trace(pen, curve(78, 34, 58, 12, 44, 40), 4, coal)
            trace(pen, curve(106, 32, 128, 8, 142, 36), 4, coal)
        } else {
            trace(pen, curve(80, 34, 70, 6, 46, 6), 4, coal)
            trace(pen, curve(104, 32, 118, 4, 146, 10), 4, coal)
        }

        // A narrow head that ends in a sharp chin.
        var head = Path()
        head.move(to: CGPoint(x: 56, y: 48))
        head.addCurve(to: CGPoint(x: 132, y: 50), control1: CGPoint(x: 66, y: 20), control2: CGPoint(x: 126, y: 20))
        head.addCurve(to: CGPoint(x: 84, y: 108), control1: CGPoint(x: 134, y: 80), control2: CGPoint(x: 108, y: 106))
        head.addCurve(to: CGPoint(x: 56, y: 48), control1: CGPoint(x: 66, y: 104), control2: CGPoint(x: 52, y: 76))
        head.closeSubpath()
        shape(pen, head, acid)
        var cap = pen
        cap.clip(to: head)
        cap.fill(oval(94, 24, 42, 19), with: .color(coal))
        trace(pen, head, 3.5)

        if isBeaten {
            // Dizzy.
            for x in [CGFloat(74), 110] {
                shape(pen, oval(x, 62, 13, 13), .white, outline: 3)
                var spiral = Path()
                for i in 0...24 {
                    let a = CGFloat(i) / 24 * 4 * .pi, r = 1 + CGFloat(i) / 24 * 8.5
                    let p = CGPoint(x: x + cos(a) * r, y: 62 + sin(a) * r)
                    if i == 0 { spiral.move(to: p) } else { spiral.addLine(to: p) }
                }
                trace(pen, spiral, 2.2, coal)
            }
            trace(pen, line([CGPoint(x: 74, y: 88), CGPoint(x: 81, y: 84), CGPoint(x: 88, y: 90), CGPoint(x: 95, y: 84), CGPoint(x: 102, y: 88)]), 3.5, coal)
            // A lump and a plaster.
            shape(pen, oval(118, 27, 11, 10), Color(red: 0.95, green: 0.50, blue: 0.42), outline: 3)
            turned(pen, 118, 27, degrees: -20) {
                shape($0, Path(roundedRect: CGRect(x: -12, y: -4, width: 24, height: 8), cornerRadius: 4), fuzz, outline: 2)
            }
        } else {
            // Half-closed eyes and a crooked smile.
            for (x, inner) in [(74, 1), (110, -1)] as [(CGFloat, CGFloat)] {
                let eye = oval(x, 64, 14, 12)
                shape(pen, eye, .white, outline: 3)
                pen.fill(oval(x - 5, 67, 4.5, 6), with: .color(Color(red: 0.72, green: 0.12, blue: 0.10)))
                var lid = pen
                lid.clip(to: eye)
                lid.fill(line([CGPoint(x: x - 18, y: 46), CGPoint(x: x + 18, y: 46), CGPoint(x: x + 18, y: 61 + inner * 4),
                               CGPoint(x: x - 18, y: 61 - inner * 4)]), with: .color(coal))
                trace(pen, line([CGPoint(x: x - 16, y: 59 - inner * 5), CGPoint(x: x + 16, y: 59 + inner * 5)]), 5, coal)
            }
            trace(pen, curve(70, 86, 88, 98, 108, 80), 4, coal)
            // One fang.
            shape(pen, line([CGPoint(x: 78, y: 90), CGPoint(x: 86, y: 91), CGPoint(x: 81, y: 99), CGPoint(x: 78, y: 90)]), .white, outline: 2)
        }
    }
}
