import SceneKit

/// Result of interpreting a drag gesture that started on a cubie face, into
/// a face-turn move — ported from the web app's pointermove handler, which
/// was itself verified via a headless harness before being trusted. Kept as
/// a pure function (a `projectToScreen` closure stands in for the live
/// SCNView) so the geometric reasoning can be unit-tested without a real
/// gesture or rendering pipeline.
struct DragInterpretation {
    let moveCode: String
    let rotationAxis: Character
    let layerCoord: Int
    let angleSign: Float
}

private func normalizedDot(_ v: (x: Float, y: Float), _ w: (x: Float, y: Float)) -> Float {
    let lv = (v.x * v.x + v.y * v.y).squareRoot()
    let lw = (w.x * w.x + w.y * w.y).squareRoot()
    if lv == 0 || lw == 0 { return 0 }
    return (v.x * w.x + v.y * w.y) / (lv * lw)
}

/// - Parameters:
///   - hitAxis: the axis normal to the sticker face the drag started on.
///   - hitPointWorld: world-space point where the drag started.
///   - cubieCoordFor: grid coordinate (-1, 0, or 1) of the hit cubie along a
///     given axis — used to find which layer would be turned.
///   - mouseDelta: drag vector in screen points (dx, dy), y-down.
///   - projectToScreen: world point -> screen point (x, y in points, y-down).
/// - Returns: nil for a middle-slice drag (not a supported move on a 3x3).
func interpretDrag(
    hitAxis: Character,
    hitPointWorld: SCNVector3,
    cubieCoordFor: (Character) -> Int,
    mouseDelta: (dx: Float, dy: Float),
    projectToScreen: (SCNVector3) -> (x: Float, y: Float)
) -> DragInterpretation? {
    let tangentAxes: [Character] = ["x", "y", "z"].filter { $0 != hitAxis }

    let screenP0 = projectToScreen(hitPointWorld)
    let screenDeltas: [(x: Float, y: Float)] = tangentAxes.map { axis in
        let av = axisVector(axis)
        let p1 = SCNVector3(hitPointWorld.x + av.x * 0.3, hitPointWorld.y + av.y * 0.3, hitPointWorld.z + av.z * 0.3)
        let s1 = projectToScreen(p1)
        return (s1.x - screenP0.x, s1.y - screenP0.y)
    }

    let mouseVec = (x: mouseDelta.dx, y: mouseDelta.dy)
    let dots = screenDeltas.map { normalizedDot(mouseVec, $0) }
    let dominant = abs(dots[0]) >= abs(dots[1]) ? 0 : 1
    let dragAxis = tangentAxes[dominant]
    let dragSign: Float = dots[dominant] >= 0 ? 1 : -1
    let rotationAxis = tangentAxes[1 - dominant]

    let layerCoord = cubieCoordFor(rotationAxis)
    if layerCoord == 0 { return nil } // middle-slice turn — not part of this move set

    // Velocity of the hit point under a small positive rotation around
    // +rotationAxis is (rotationAxis x hitPoint) — compare its component
    // along the drag axis to the drag's own sign to know which rotation
    // direction matches the gesture.
    let vel = cross(axisVector(rotationAxis), hitPointWorld)
    let velAlongDragAxis: Float = dragAxis == "x" ? vel.x : (dragAxis == "y" ? vel.y : vel.z)
    let geometricSign: Float = (velAlongDragAxis >= 0 ? 1 : -1) * dragSign

    // A layer on the positive end of its axis reads "+" (clockwise, viewed
    // from outside it) as a NEGATIVE right-hand-rule rotation, and a layer
    // on the negative end reads "+" as POSITIVE — the viewer is looking
    // from the opposite side, which flips the sense.
    let baseSign: Float = layerCoord > 0 ? -1 : 1
    let direction: Character = geometricSign == baseSign ? "+" : "-"
    let faceCode = moveFaceCode(axis: rotationAxis, coord: layerCoord)

    return DragInterpretation(moveCode: "\(faceCode)\(direction)", rotationAxis: rotationAxis, layerCoord: layerCoord, angleSign: geometricSign)
}
