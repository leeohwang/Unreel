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
        recognizers = [pan, pinch, tap, doubleTap]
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
        pan.setTranslation(.zero, in: view)
        switch pan.state {
        case .began, .changed:
            stopCamera()
            isDragging = true
            // During a pinch, the pinch moves the camera.
            guard pinchAnchor == nil else { return }
            let s = eye.xScale
            setCamera(center: CGPoint(x: eye.position.x - step.x * s, y: eye.position.y + step.y * s), scale: s)
            isAtHome = false
        case .ended:
            isDragging = false
            guard pinchAnchor == nil, snapshot?.reduceMotion != true else { return }
            let v = pan.velocity(in: view)
            glideVelocity = CGVector(dx: -v.x * eye.xScale, dy: v.y * eye.xScale)
        default:
            isDragging = false
        }
    }

    @objc private func handlePinch(_ pinch: UIPinchGestureRecognizer) {
        guard let view = pinch.view else { return }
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
        guard tap.state == .ended, let view = tap.view else { return }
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

    /// The closest and furthest zoom for this screen.
    var scaleLimits: (near: CGFloat, far: CGFloat) {
        let world = HiveLayout.worldSize
        let largest = min(world.width / max(size.width, 1), world.height / max(size.height, 1))
        let far = min(homeScale * 1.1, largest)
        return (far / 3.3, far)
    }

    /// The zoom that shows the whole colony between the bars at the top and bottom.
    private var homeScale: CGFloat {
        let home = HiveLayout.homeRect
        let height = max(size.height - insets.top - insets.bottom, 100)
        return max(home.width / max(size.width, 1), home.height / height)
    }

    private var homeGoal: CameraGoal {
        let scale = min(homeScale, scaleLimits.far)
        let home = HiveLayout.homeRect
        // The free part of the screen isn't centred, so the camera sits a little off.
        let shift = (insets.top - insets.bottom) / 2 * scale
        return CameraGoal(center: CGPoint(x: home.midX, y: home.midY + shift), scale: scale)
    }

    func setInsets(_ new: UIEdgeInsets) {
        guard new != insets else { return }
        insets = new
        cameraLimitsChanged()
    }

    /// After a new size: back to the whole colony, or just inside the limits if the player has moved.
    func cameraLimitsChanged() {
        guard size.width > 1, size.height > 1 else { return }
        if isAtHome {
            let goal = homeGoal
            setCamera(center: goal.center, scale: goal.scale)
        } else {
            setCamera(center: eye.position, scale: eye.xScale)
        }
    }

    /// Shows the whole colony again.
    func recenter() {
        moveCamera(to: homeGoal)
        isAtHome = true
    }

    /// Brings a structure into the upper part of the screen, where its sheet doesn't cover it.
    func reveal(_ kind: StructureKind) {
        let scale = min(eye.xScale, scaleLimits.far * 0.8)
        let point = HiveLayout.point(kind)
        let spot = CGPoint(x: size.width / 2, y: insets.top + (size.height * 0.5 - insets.top) * 0.62)
        moveCamera(to: CameraGoal(center: center(showing: CGPoint(x: point.x, y: point.y + 40), at: spot, scale: scale), scale: scale))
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
        if let goal = cameraGoal {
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
        if s != eye.xScale {
            eye.setScale(s)
            updateTags(animated: true)
        }
        eye.position = clamped(center, scale: s)
    }

    /// Keeps what the camera sees inside the world.
    private func clamped(_ p: CGPoint, scale: CGFloat) -> CGPoint {
        let world = HiveLayout.worldRect
        let halfWidth = size.width * scale / 2, halfHeight = size.height * scale / 2
        let x = halfWidth * 2 >= world.width ? world.midX : min(max(p.x, world.minX + halfWidth), world.maxX - halfWidth)
        let y = halfHeight * 2 >= world.height ? world.midY : min(max(p.y, world.minY + halfHeight), world.maxY - halfHeight)
        return CGPoint(x: x, y: y)
    }

    // MARK: Screen and world

    /// The spot of the world under a point of the view (whose y points down).
    /// The scene is always as large as its view, because of `.resizeFill`.
    func worldPoint(_ p: CGPoint) -> CGPoint {
        CGPoint(x: eye.position.x + (p.x - size.width / 2) * eye.xScale,
                y: eye.position.y - (p.y - size.height / 2) * eye.xScale)
    }

    /// Where the camera must be for `anchor` to appear at `p` in the view.
    private func center(showing anchor: CGPoint, at p: CGPoint, scale: CGFloat) -> CGPoint {
        CGPoint(x: anchor.x - (p.x - size.width / 2) * scale, y: anchor.y + (p.y - size.height / 2) * scale)
    }
}
