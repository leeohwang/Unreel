import SwiftUI

extension HiveLayout {
    /// A flat-topped hexagon, for windows, flakes and buttons. It looks the same whether
    /// y points up or down. (Cells of the comb are pointy-topped: `HiveBrush.cellCorners`.)
    static func hexPath(center: CGPoint = .zero, radius: CGFloat, tilt: CGFloat = 1) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<6 {
            let angle = CGFloat(i) * .pi / 3
            let point = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle) * tilt)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// A flat hexagon for SwiftUI views.
struct HexShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path(HiveLayout.hexPath(center: CGPoint(x: rect.midX, y: rect.midY), radius: rect.width / 2))
    }
}
