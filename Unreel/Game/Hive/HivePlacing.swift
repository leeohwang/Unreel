import SpriteKit
import UIKit

/// Setting something down on the comb: a full-strength picture of it that follows the
/// finger from cell to cell, over cells that glow green or red. What happens when the
/// player says yes or no is decided in HiveGuide.swift.
extension HiveScene {

    static let lift: CGFloat = 16

    /// Puts `new` in the player's hand and brings it into view.
    func beginPlacing(_ new: HivePlacement, level: Int) {
        endPlacing()
        var placing = new
        placing.at = HiveLayout.onComb(new.at)
        placing.fits = map.fits(new.kind, at: placing.at, moving: new.moving)
        placement = placing
        if let id = new.moving { figures[id]?.isLifted = true }

        let node = StructureNode(kind: new.kind, variant: new.variant)
        node.show(level: max(level, 1), isWorkedOn: false, variant: new.kind == .wall ? 0 : new.variant)
        // Held a little above the comb, so the lit cells under it are plain to see.
        for part in node.children { part.position.y += HiveScene.lift }
        hand.addChild(node)
        ghost = node
        showGrid(true)
        showGhost()
        if snapshot?.reduceMotion != true { node.bounce(big: false) }
        onPlacement?(placing)
    }

    /// Empties the player's hand. A moved structure stands at `spot` right away, so it
    /// doesn't flash at its old place until the next snapshot arrives.
    func endPlacing(at spot: Hex? = nil) {
        if let id = placement?.moving, let figure = figures[id] {
            if let spot { figure.stand(at: spot) }
            figure.isLifted = false
        }
        placement = nil
        ghostGrip = nil
        ghost?.removeFromParent()
        ghost = nil
        ghostMark.isHidden = true
        showGrid(isRearranging)
        viewChanged = true
    }

    /// Moves the thing in the player's hand to a cell.
    func moveGhost(to hex: Hex) {
        guard var placing = placement else { return }
        let hex = HiveLayout.onComb(hex)
        guard hex != placing.at else { return }
        placing.at = hex
        placing.fits = map.fits(placing.kind, at: hex, moving: placing.moving)
        placement = placing
        showGhost()
        onPlacement?(placing)
    }

    /// Moves it to the cell that puts its middle closest to a point of the world.
    func moveGhost(toward p: CGPoint) {
        guard let kind = placement?.kind else { return }
        moveGhost(to: HiveLayout.anchor(kind, centeredAt: p))
    }

    /// Something else on the comb changed, so the spot may have become free or taken.
    func refreshPlacement() {
        guard var placing = placement else { return }
        if let id = placing.moving, figures[id] == nil {
            endPlacing()
            return
        }
        if let id = placing.moving { figures[id]?.isLifted = true }
        let fits = map.fits(placing.kind, at: placing.at, moving: placing.moving)
        guard fits != placing.fits else { return }
        placing.fits = fits
        placement = placing
        showGhost()
        onPlacement?(placing)
    }

    private func showGhost() {
        guard let placement, let ghost else { return }
        ghost.position = HiveLayout.point(placement.kind, at: placement.at)
        ghostMark.show(placement.kind, at: placement.at, color: placement.fits
            ? UIColor(red: 0.35, green: 0.90, blue: 0.35, alpha: 1) : UIColor(red: 1.0, green: 0.28, blue: 0.22, alpha: 1))
        viewChanged = true
    }

    /// The top of the picture in the player's hand, in world points.
    var ghostTop: CGPoint? {
        guard placement != nil, let ghost else { return nil }
        return CGPoint(x: ghost.position.x, y: ghost.position.y + ghost.topHeight + HiveScene.lift)
    }

    // MARK: Dragging

    /// Whether a finger at `p` in the view is on the thing being placed, give or take a fingertip.
    func isOnGhost(_ p: CGPoint) -> Bool {
        guard let placement, let ghost else { return false }
        let spot = worldPoint(p)
        let slack = 22 * eye.xScale
        let dx = abs(spot.x - ghost.position.x), dy = spot.y - ghost.position.y
        return dx < HiveLayout.halfWidth(placement.kind) + slack
            && dy > -HiveLayout.front(placement.kind) - slack && dy < ghost.topHeight + slack * 0.5
    }

    func grabGhost(at p: CGPoint) {
        guard let ghost else { return }
        let spot = worldPoint(p)
        ghostGrip = CGVector(dx: ghost.position.x - spot.x, dy: ghost.position.y - spot.y)
        fingerSpot = p
        stopCamera()
    }

    func dragGhost(to p: CGPoint) {
        fingerSpot = p
        guard let ghostGrip else { return }
        let spot = worldPoint(p)
        moveGhost(toward: CGPoint(x: spot.x + ghostGrip.dx, y: spot.y + ghostGrip.dy))
    }

    /// How fast the camera follows a drag near the edge of the screen: -1...1 each way.
    var edgePull: CGVector {
        guard ghostGrip != nil else { return .zero }
        func pull(_ inside: CGFloat) -> CGFloat { min(max((54 - inside) / 54, 0), 1) }
        let left = pull(fingerSpot.x), right = pull(size.width - fingerSpot.x)
        let top = pull(fingerSpot.y - insets.top), bottom = pull(size.height - insets.bottom - fingerSpot.y)
        return CGVector(dx: right - left, dy: top - bottom)
    }

    // MARK: The grid

    /// Outlines of the cells, faint, over the ground. Drawn the first time they are needed.
    func showGrid(_ shows: Bool) {
        if gridSprite == nil, shows {
            let sprite = SKSpriteNode(color: .clear, size: HiveGround.area.size)
            sprite.zPosition = -450
            addChild(sprite)
            gridSprite = sprite
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let image = HiveGround.grid()
                DispatchQueue.main.async { [weak self] in
                    guard let sprite = self?.gridSprite else { return }
                    sprite.texture = SKTexture(image: image)
                    sprite.color = .white
                }
            }
        }
        guard let gridSprite else { return }
        gridSprite.removeAllActions()
        gridSprite.run(SKAction.fadeAlpha(to: shows ? 0.6 : 0, duration: 0.2))
    }
}
