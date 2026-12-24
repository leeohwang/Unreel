import SpriteKit
import UIKit

/// Where the camera is heading by itself.
struct CameraGoal {
    var center: CGPoint
    var scale: CGFloat
}

/// Panning and zooming. The camera's scale is how many world points one screen
/// point shows, so a larger scale is further away.
extension HiveScene: UIGestureRecognizerDelegate {

    // MARK: Gestures

    func addGestures(to view: SKView) {
        removeGestures(from: view)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        // Holding a finger on a structure picks it up.
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(handleHold(_:)))
        hold.minimumPressDuration = 0.4
        tap.require(toFail: hold)
        recognizers = [pan, pinch, tap, doubleTap, hold]
        for recognizer in recognizers {
            recognizer.delegate = self
            view.addGestureRecognizer(recognizer)
        }
    }

    func removeGestures(from view: SKView) {
        for recognizer in recognizers { view.removeGestureRecognizer(recognizer) }
        recognizers = []
        isDragging = false
        pinchAnchor = nil
        ghostGrip = nil
    }

    /// The hive's own gestures may overlap: a pinch can start while panning, and a
    /// single tap answers at once instead of waiting to see if a second one follows.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        recognizers.contains(gestureRecognizer) && recognizers.contains(other)
    }

    func stopCamera() {
        glideVelocity = .zero
        if cameraGoal != nil { isAtHome = false }
        cameraGoal = nil
    }

    @objc private func handlePan(_ pan: UIPanGestureRecognizer) {
        guard let view = pan.view else { return }
        let step = pan.translation(in: view)
        let finger = pan.location(in: view)
        pan.setTranslation(.zero, in: view)

        // A finger that comes down on the thing being placed drags it, not the camera.
        if pan.state == .began, ghostGrip == nil {
            let start = CGPoint(x: finger.x - step.x, y: finger.y - step.y)
            if isOnGhost(start) { grabGhost(at: start) }
        }
        if ghostGrip != nil {
            switch pan.state {
            case .began, .changed:
                isDragging = true
                if pinchAnchor == nil { dragGhost(to: finger) }
            default:
                isDragging = false
                ghostGrip = nil
            }
            return
        }

        switch pan.state {
        case .began, .changed:
            guard allowsCamera else { return }
            stopCamera()
            isDragging = true
            // During a pinch, the pinch moves the camera.
            guard pinchAnchor == nil else { return }
            let s = eye.xScale
            setCamera(center: CGPoint(x: eye.position.x - step.x * s, y: eye.position.y + step.y * s), scale: s)
            isAtHome = false
        case .ended:
            let wasDragging = isDragging
            isDragging = false
            guard wasDragging, pinchAnchor == nil, snapshot?.reduceMotion != true else { return }
            let v = pan.velocity(in: view)
            glideVelocity = CGVector(dx: -v.x * eye.xScale, dy: v.y * eye.xScale)
        default:
            isDragging = false
        }
    }

    /// Picks a structure up. The same finger can go on to drag it.
    @objc private func handleHold(_ hold: UILongPressGestureRecognizer) {
        guard let view = hold.view else { return }
        let finger = hold.location(in: view)
        switch hold.state {
        case .began:
            guard placement == nil, pinchAnchor == nil, let id = structure(at: worldPoint(finger)) else { return }
            onPickUp?(id)
            if placement != nil { grabGhost(at: finger) }
        case .changed:
            if ghostGrip != nil, pinchAnchor == nil {
                isDragging = true
                dragGhost(to: finger)
            }
        default:
            ghostGrip = nil
            isDragging = false
        }
    }

    @objc private func handlePinch(_ pinch: UIPinchGestureRecognizer) {
        guard let view = pinch.view else { return }
        guard allowsCamera else {
            pinchAnchor = nil
            return
        }
        switch pinch.state {
        case .began, .changed:
            // With one finger lifted, the middle of the pinch would jump.
            guard pinch.numberOfTouches >= 2 else {
                pinchAnchor = nil
                return
            }
            let middle = pinch.location(in: view)
            if pinchAnchor == nil {
                stopCamera()
                pinchStartScale = eye.xScale * pinch.scale
                pinchAnchor = worldPoint(middle)
            }
            guard let anchor = pinchAnchor else { return }
            let limits = scaleLimits
            let scale = min(max(pinchStartScale / max(pinch.scale, 0.01), limits.near), limits.far)
            // Keep the same spot of the world under the fingers.
            setCamera(center: center(showing: anchor, at: middle, scale: scale), scale: scale)
            isAtHome = false
        default:
            pinchAnchor = nil
        }
    }

    @objc private func handleTap(_ tap: UITapGestureRecognizer) {
        guard tap.state == .ended, let view = tap.view else { return }
        tapped(at: worldPoint(tap.location(in: view)))
    }

    @objc private func handleDoubleTap(_ tap: UITapGestureRecognizer) {
        guard tap.state == .ended, let view = tap.view, allowsCamera, placement == nil else { return }
        let spot = tap.location(in: view)
        let anchor = worldPoint(spot)
        // On a structure, the first tap has already opened its sheet.
        guard structure(at: anchor) == nil else { return }
        let limits = scaleLimits
        // Closer each time; from close up, back out again.
        let scale = eye.xScale < limits.near * 1.1 ? limits.far * 0.8 : max(eye.xScale / 1.8, limits.near)
        moveCamera(to: CameraGoal(center: center(showing: anchor, at: spot, scale: scale), scale: scale))
        isAtHome = false
    }

    // MARK: Where the camera may go

    /// The scale at which this many cells fit along the shorter side of the screen.
    private func scale(cellsAcross cells: CGFloat) -> CGFloat {
        cells * HiveLayout.cellWidth / max(min(size.width, size.height), 1)
    }

    /// The closest and furthest zoom for this screen: from one large chamber to the whole comb.
    var scaleLimits: (near: CGFloat, far: CGFloat) {
        let world = HiveLayout.worldSize
        let largest = min(world.width / max(size.width, 1), world.height / max(size.height, 1))
        return (scale(cellsAcross: HiveLayout.cellsAcrossNear), min(scale(cellsAcross: HiveLayout.cellsAcrossFar), largest))
    }

    /// The usual zoom: the chambers with open comb around them.
    var homeScale: CGFloat { min(scale(cellsAcross: HiveLayout.cellsAcrossAtHome), scaleLimits.far) }

    /// The middle of all the chambers, wherever the player has put them.
    /// In winter it is the cluster around the queen, from a little closer.
    private var homeGoal: CameraGoal {
        if snapshot?.isWintering == true, let queen = figures.values.first(where: { $0.kind == .queensChamber }) {
            let scale = max(homeScale / 1.3, scaleLimits.near)
            let middle = CGPoint(x: queen.middle.x, y: queen.middle.y + 20)
            return CameraGoal(center: center(showing: middle, at: freeMiddle, scale: scale), scale: scale)
        }
        let (middle, scale) = homeView
        return CameraGoal(center: center(showing: middle, at: freeMiddle, scale: scale), scale: scale)
    }

    /// What home shows: the queen, and the chambers nearest her as long as they fit between
    /// the bars, with their roofs and with the bubbles they can wear. A chamber far off, such
    /// as a Guard Post at the gate, is left out so that it does not push the others under the tabs.
    private var homeView: (middle: CGPoint, scale: CGFloat) {
        // Bubbles keep their size on screen, so the room they need grows as home backs away.
        var view = homeView(bubbleScale: homeScale)
        for _ in 0..<3 where view.scale > homeScale { view = homeView(bubbleScale: view.scale) }
        return view
    }

    private func homeView(bubbleScale: CGFloat) -> (middle: CGPoint, scale: CGFloat) {
        let chambers = figures.values.filter { !$0.kind.isInstant }
        let heart = chambers.first { $0.kind == .queensChamber }?.middle ?? .zero
        func far(_ figure: StructureFigure) -> CGFloat { hypot(figure.middle.x - heart.x, figure.middle.y - heart.y) }
        let free = CGSize(width: max(size.width - insets.left - insets.right, 1), height: max(size.height - insets.top - insets.bottom, 1))
        func fit(_ box: CGRect) -> CGFloat { max(box.width / free.width, box.height / free.height) }
        func holds(_ figure: StructureFigure) -> Bool { Harvest.allCases.contains { $0.chamber == figure.kind } }
        let widest = min(scale(cellsAcross: HiveLayout.cellsAcrossAtHomeMost), scaleLimits.far)
        let usual = min(scale(cellsAcross: HiveLayout.cellsAcrossAtHomeOthers), widest)
        var box = CGRect.null
        // First the chambers there is something to collect from: home backs away as far as they
        // need. The others join only while that takes little or no more.
        for figure in chambers.sorted(by: { (holds($0) ? 0 : 1, far($0)) < (holds($1) ? 0 : 1, far($1)) }) {
            let half = HiveLayout.halfWidth(figure.kind), front = HiveLayout.front(figure.kind)
            let top = figure.node.topHeight + (holds(figure) ? 8 + CollectBubble.reach * bubbleScale : 0)
            let grown = box.union(CGRect(x: figure.middle.x - half, y: figure.middle.y - front, width: half * 2, height: front + top))
            let most = holds(figure) ? widest : max(usual, box.isNull ? 0 : fit(box))
            guard box.isNull || fit(grown) <= most else { continue }
            box = grown
        }
        guard !box.isNull else { return (.zero, homeScale) }
        return (CGPoint(x: box.midX, y: box.midY), min(max(homeScale, fit(box)), max(widest, homeScale)))
    }

    /// The middle of the part of the screen that no bars cover.
    private var freeMiddle: CGPoint {
        CGPoint(x: (insets.left + size.width - insets.right) / 2, y: (insets.top + size.height - insets.bottom) / 2)
    }

    func setInsets(_ new: UIEdgeInsets) {
        guard new != insets else { return }
        insets = new
        cameraLimitsChanged()
    }

    /// After a new size: back to the chambers, or just inside the limits if the player has moved.
    func cameraLimitsChanged() {
        guard size.width > 1, size.height > 1 else { return }
        if isAtHome {
            let goal = homeGoal
            setCamera(center: goal.center, scale: goal.scale)
        } else {
            setCamera(center: eye.position, scale: eye.xScale)
        }
    }

    /// Back to the chambers at the usual zoom or, when already there, out to the whole comb.
    func recenter() {
        if isAtHome, cameraGoal == nil, abs(eye.xScale - homeGoal.scale) < 0.05 {
            let far = scaleLimits.far
            moveCamera(to: CameraGoal(center: center(showing: .zero, at: freeMiddle, scale: far), scale: far))
            isAtHome = false
        } else {
            moveCamera(to: homeGoal)
            isAtHome = true
        }
    }

    /// Out to the whole comb, from wherever the camera is.
    func showWholeHive() {
        let far = scaleLimits.far
        moveCamera(to: CameraGoal(center: center(showing: .zero, at: freeMiddle, scale: far), scale: far))
        isAtHome = false
    }

    /// To wherever home is now.
    func goHome() {
        moveCamera(to: homeGoal)
        isAtHome = true
    }

    /// Brings a structure to the middle, for when its sheet closes again.
    func reveal(_ point: CGPoint) {
        let scale = min(eye.xScale, homeScale)
        moveCamera(to: CameraGoal(center: center(showing: CGPoint(x: point.x, y: point.y + 40), at: freeMiddle, scale: scale), scale: scale))
        isAtHome = false
    }

    /// Moves the camera so that `point` is in the middle of the free part of the screen.
    /// `zoom` 1 is the usual distance and 2 is twice as close; nil keeps the current one.
    func focus(on point: CGPoint, zoom: CGFloat?) {
        guard size.width > 1 else { return }
        let scale = zoom.map { homeScale / max($0, 0.1) } ?? eye.xScale
        // The tick and the cross float over what is being placed, and need room above it.
        let spot = CGPoint(x: freeMiddle.x, y: freeMiddle.y + (placement == nil ? 0 : 50))
        moveCamera(to: CameraGoal(center: center(showing: point, at: spot, scale: scale), scale: scale))
        isAtHome = false
    }

    private func moveCamera(to goal: CameraGoal) {
        glideVelocity = .zero
        let limits = scaleLimits
        let scale = min(max(goal.scale, limits.near), limits.far)
        let inside = CameraGoal(center: clamped(goal.center, scale: scale), scale: scale)
        if snapshot?.reduceMotion == true {
            cameraGoal = nil
            setCamera(center: inside.center, scale: inside.scale)
        } else {
            cameraGoal = inside
        }
    }

    // MARK: Each frame

    /// Glides on after a drag, or eases towards the goal.
    func moveCamera(_ dt: TimeInterval) {
        let t = CGFloat(dt)
        let pull = edgePull
        if pull != .zero, pinchAnchor == nil {
            // The thing being dragged is at the edge of the screen: follow it.
            let speed = 460 * eye.xScale * t
            setCamera(center: CGPoint(x: eye.position.x + pull.dx * speed, y: eye.position.y + pull.dy * speed), scale: eye.xScale)
            isAtHome = false
            dragGhost(to: fingerSpot)
        } else if let goal = cameraGoal {
            let k = 1 - exp(-t * 7)
            let scale = eye.xScale * pow(goal.scale / eye.xScale, k)
            let center = CGPoint(x: eye.position.x + (goal.center.x - eye.position.x) * k,
                                 y: eye.position.y + (goal.center.y - eye.position.y) * k)
            if abs(goal.scale - scale) < 0.003, hypot(goal.center.x - center.x, goal.center.y - center.y) < 0.6 {
                cameraGoal = nil
                setCamera(center: goal.center, scale: goal.scale)
            } else {
                setCamera(center: center, scale: scale)
            }
        } else if hypot(glideVelocity.dx, glideVelocity.dy) > 12 {
            setCamera(center: CGPoint(x: eye.position.x + glideVelocity.dx * t, y: eye.position.y + glideVelocity.dy * t),
                      scale: eye.xScale)
            let slow = pow(CGFloat(0.04), t)
            glideVelocity = CGVector(dx: glideVelocity.dx * slow, dy: glideVelocity.dy * slow)
        } else {
            glideVelocity = .zero
        }

        // Smoother while the camera moves, and easy on the battery otherwise.
        let isMoving = isDragging || pinchAnchor != nil || cameraGoal != nil || glideVelocity != .zero
        let rate = isMoving ? 60 : 30
        if let view, view.preferredFramesPerSecond != rate { view.preferredFramesPerSecond = rate }
    }

    private func setCamera(center: CGPoint, scale: CGFloat) {
        let limits = scaleLimits
        let s = min(max(scale, limits.near), limits.far)
        let old = eye.xScale
        if s != old {
            eye.setScale(s)
            updateTags(animated: true)
        }
        let place = clamped(center, scale: s)
        guard place != eye.position || s != old else { return }
        eye.position = place
        viewChanged = true
    }

    /// Keeps what the camera sees inside the world, and the comb near the middle of the screen.
    private func clamped(_ p: CGPoint, scale: CGFloat) -> CGPoint {
        let world = HiveLayout.worldRect
        let comb = HiveLayout.combRect.insetBy(dx: -40, dy: -160)
        let halfWidth = size.width * scale / 2, halfHeight = size.height * scale / 2
        func inside(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
            low > high ? (low + high) / 2 : min(max(value, low), high)
        }
        return CGPoint(x: inside(p.x, max(world.minX + halfWidth, comb.minX), min(world.maxX - halfWidth, comb.maxX)),
                       y: inside(p.y, max(world.minY + halfHeight, comb.minY), min(world.maxY - halfHeight, comb.maxY)))
    }

    // MARK: Screen and world

    /// The spot of the world under a point of the view (whose y points down).
    /// The scene is always as large as its view, because of `.resizeFill`.
    func worldPoint(_ p: CGPoint) -> CGPoint {
        CGPoint(x: eye.position.x + (p.x - size.width / 2) * eye.xScale,
                y: eye.position.y - (p.y - size.height / 2) * eye.xScale)
    }

    /// The point of the view over a spot of the world.
    func viewPoint(_ p: CGPoint) -> CGPoint {
        CGPoint(x: size.width / 2 + (p.x - eye.position.x) / eye.xScale,
                y: size.height / 2 - (p.y - eye.position.y) / eye.xScale)
    }

    /// Where the camera must be for `anchor` to appear at `p` in the view.
    private func center(showing anchor: CGPoint, at p: CGPoint, scale: CGFloat) -> CGPoint {
        CGPoint(x: anchor.x - (p.x - size.width / 2) * scale, y: anchor.y + (p.y - size.height / 2) * scale)
    }
}
