import SpriteKit
import UIKit

/// SpriteKit textures for the art named in `Art`: the final image when it is in
/// the asset catalog, otherwise a drawn placeholder.
enum HiveTextures {
    /// A bee seen from above, facing right. Final "bee-worker" art should face right too.
    static let bee: SKTexture = {
        if let image = UIImage(named: Art.beeImageName) { return SKTexture(image: image) }
        return SKTexture(image: drawBee())
    }()

    /// Final art for a structure, or nil when only the placeholder exists.
    static func structure(_ kind: StructureKind) -> SKTexture? {
        guard let image = UIImage(named: Art.imageName(kind)) else { return nil }
        return SKTexture(image: image)
    }

    /// The structure's SF Symbol, drawn into a square texture.
    static func symbol(_ kind: StructureKind, side: CGFloat) -> SKTexture {
        let config = UIImage.SymbolConfiguration(pointSize: side * 0.75, weight: .semibold)
        let size = CGSize(width: side, height: side)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            guard let symbol = UIImage(systemName: Art.symbol(kind), withConfiguration: config)?
                .withTintColor(UIColor(Art.ink), renderingMode: .alwaysOriginal) else { return }
            let fit = min(side / symbol.size.width, side / symbol.size.height, 1)
            let w = symbol.size.width * fit, h = symbol.size.height * fit
            symbol.draw(in: CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
        }
        return SKTexture(image: image)
    }

    private static func drawBee() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 48, height: 40)).image { context in
            let cg = context.cgContext
            let ink = UIColor(Art.ink)
            let body = CGRect(x: 6, y: 13, width: 30, height: 14)

            // Head, then the striped body.
            ink.setFill()
            cg.fillEllipse(in: CGRect(x: 32, y: 14.5, width: 11, height: 11))
            cg.saveGState()
            cg.addEllipse(in: body)
            cg.clip()
            UIColor(Art.Resource.honey.color).setFill()
            cg.fill(body)
            ink.setFill()
            for x in [6, 14, 22] { cg.fill(CGRect(x: CGFloat(x), y: 13, width: 4, height: 14)) }
            cg.restoreGState()

            // Wings, one on each side.
            UIColor(white: 1, alpha: 0.8).setFill()
            ink.withAlphaComponent(0.35).setStroke()
            cg.setLineWidth(1)
            for y in [2, 25] {
                let wing = CGRect(x: 15, y: CGFloat(y), width: 13, height: 13)
                cg.fillEllipse(in: wing)
                cg.strokeEllipse(in: wing)
            }
        }
    }
}
