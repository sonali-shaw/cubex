import SceneKit
import UIKit
import SwiftUI

final class Cubie {
    let node: SCNNode
    var gx: Int
    var gy: Int
    var gz: Int
    init(node: SCNNode, gx: Int, gy: Int, gz: Int) {
        self.node = node
        self.gx = gx
        self.gy = gy
        self.gz = gz
    }
}

/// Standard Rubik's cube colors, keyed by the single-letter codes Cube uses
/// — same values as the web app's COLORS dict.
let colorForLetter: [Character: UIColor] = [
    "w": UIColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 1),
    "g": UIColor(red: 0x00 / 255.0, green: 0xa6 / 255.0, blue: 0x51 / 255.0, alpha: 1),
    "b": UIColor(red: 0x00 / 255.0, green: 0x51 / 255.0, blue: 0xba / 255.0, alpha: 1),
    "y": UIColor(red: 1.00, green: 0xd5 / 255.0, blue: 0x00 / 255.0, alpha: 1),
    "o": UIColor(red: 1.00, green: 0x58 / 255.0, blue: 0x00 / 255.0, alpha: 1),
    "r": UIColor(red: 0xc4 / 255.0, green: 0x1e / 255.0, blue: 0x3a / 255.0, alpha: 1),
]

// internal (not private) so tests can verify a non-sticker face actually
// reverts to this color rather than keeping a stale sticker color.
let innerColor = UIColor(white: 0.08, alpha: 1)

/// Display names for the "Viewing: ___" label, keyed the same as faceAxis.
let faceDisplayName: [String: String] = [
    "front": "Front", "right": "Right", "left": "Left",
    "post": "Post (Back)", "top": "Top", "bottom": "Bottom",
]

@MainActor
final class CubeSceneCoordinator: NSObject, ObservableObject {
    let cube = Cube()
    let scene = SCNScene()
    let cameraNode = SCNNode()
    private(set) var cubies: [Cubie] = []
    private let cubeGroup = SCNNode()

    @Published var isWon = false
    @Published var busy = false
    // The face whose outward normal is most aligned with the camera's
    // direction from the origin — i.e. whichever face you're looking
    // straight-ish at right now. Kept up to date by updateCameraPosition().
    @Published var viewingFaceName = "Front"

    // ---------- solve playback state ----------
    @Published var isSolving = false
    @Published var solveEntries: [(stepName: String, entry: SolverInstruction)] = []
    @Published var currentSolveIndex = 0
    @Published var isAutoPlayingAllSteps = false
    // Transient "you turned the cube" notice, shown by SolveStepBar and
    // cleared automatically a couple seconds after it's set.
    @Published var manualTurnWarning: String?
    // Move codes from manual drag-turns made since the last step boundary
    // (beginSolving, or the last successful Next Step/Back). Checked (and
    // undone) the next time Next Step is tapped.
    private var manualMovesSinceCheckpoint: [String] = []

    private let cubieSize: Float = 0.94
    private let gap: Float = 0.06
    var step: Float { cubieSize + gap }
    private let chamferRadius: CGFloat

    // ---------- camera: pure spherical orbit around the cube's fixed
    // center (0,0,0) — recomputing position from (radius, azimuth,
    // elevation) and always calling look(at: origin) guarantees the cube
    // can never drift off-center, unlike relying on SceneKit's built-in
    // allowsCameraControl (whose default target/interaction-mode isn't
    // guaranteed to stay anchored here).
    private var cameraRadius: Float = 8.0
    private var cameraAzimuth: Float = 0.68   // radians; matches the original (4.2, 3.6, 5.2) viewing angle
    private var cameraElevation: Float = 0.494 // radians
    // internal (not private) so tests can verify zoom actually clamps to these.
    let minCameraRadius: Float = 4.5
    let maxCameraRadius: Float = 16.0
    private let maxCameraElevation: Float = .pi / 2 - 0.05 // stay just short of the poles, avoids a gimbal flip
    private let minCameraElevation: Float = -(.pi / 2 - 0.05)
    override init() {
        chamferRadius = CGFloat(0.94 * 0.12)
        super.init()
        setupScene()
        buildCubies()
        refreshColors()
    }

    // ---------- scene setup ----------

    private func setupScene() {
        scene.background.contents = UIColor(red: 0x04 / 255.0, green: 0x06 / 255.0, blue: 0x0a / 255.0, alpha: 1)

        let camera = SCNCamera()
        camera.fieldOfView = 50
        // On a portrait phone screen (narrower than tall), fieldOfView's
        // default .vertical projectionDirection derives the horizontal FOV
        // from the aspect ratio, making it much narrower than 50° and
        // cropping the cube's left/right edges. Pin fieldOfView to the
        // horizontal axis instead so the full cube always fits width-wise.
        camera.projectionDirection = .horizontal
        camera.zNear = 0.01
        camera.zFar = 100
        cameraNode.camera = camera
        updateCameraPosition()
        scene.rootNode.addChildNode(cameraNode)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light!.type = .ambient
        ambient.light!.color = UIColor(white: 1, alpha: 1)
        ambient.light!.intensity = 300
        scene.rootNode.addChildNode(ambient)

        func directional(_ position: SCNVector3, intensity: CGFloat) -> SCNNode {
            let node = SCNNode()
            node.light = SCNLight()
            node.light!.type = .directional
            node.light!.intensity = intensity
            node.position = position
            node.look(at: SCNVector3(0, 0, 0))
            return node
        }
        scene.rootNode.addChildNode(directional(SCNVector3(4, 8, 6), intensity: 900))
        scene.rootNode.addChildNode(directional(SCNVector3(-6, 3, -4), intensity: 400))
        scene.rootNode.addChildNode(directional(SCNVector3(0, 0, 8), intensity: 500))

        scene.rootNode.addChildNode(cubeGroup)
    }

    private func updateCameraPosition() {
        let x = cameraRadius * cos(cameraElevation) * sin(cameraAzimuth)
        let y = cameraRadius * sin(cameraElevation)
        let z = cameraRadius * cos(cameraElevation) * cos(cameraAzimuth)
        cameraNode.position = SCNVector3(x, y, z)
        cameraNode.look(at: SCNVector3(0, 0, 0))
        updateViewingFaceName()
    }

    private static let faceOrder = ["front", "right", "left", "post", "top", "bottom"]

    /// Whichever face's outward normal has the largest dot product with the
    /// camera's position (equivalently, direction from the origin) is the
    /// one most face-on to the viewer right now.
    private func updateViewingFaceName() {
        let pos = cameraNode.position
        var best = CubeSceneCoordinator.faceOrder[0]
        var bestDot = -Float.greatestFiniteMagnitude
        for face in CubeSceneCoordinator.faceOrder {
            let axisSign = faceAxis[face]!
            let normal = axisVector(axisSign.axis)
            let signedNormal = SCNVector3(
                normal.x * Float(axisSign.sign),
                normal.y * Float(axisSign.sign),
                normal.z * Float(axisSign.sign)
            )
            let d = dot(pos, signedNormal)
            if d > bestDot {
                bestDot = d
                best = face
            }
        }
        viewingFaceName = faceDisplayName[best] ?? best.capitalized
    }

    /// Orbits the camera around the cube's fixed center by a screen-space
    /// drag delta (points). Called every touch-moved frame with the
    /// INCREMENTAL delta since the last call, not the total drag distance.
    func orbitCamera(deltaX: Float, deltaY: Float) {
        let sensitivity: Float = 0.006
        cameraAzimuth -= deltaX * sensitivity
        cameraElevation = min(maxCameraElevation, max(minCameraElevation, cameraElevation + deltaY * sensitivity))
        updateCameraPosition()
    }

    /// Zooms by a pinch gesture's incremental scale factor (>1 = fingers
    /// spreading apart = zoom in = smaller radius; <1 = zoom out).
    func zoomCamera(incrementalScale: Float) {
        guard incrementalScale > 0 else { return }
        cameraRadius = min(maxCameraRadius, max(minCameraRadius, cameraRadius / incrementalScale))
        updateCameraPosition()
    }

    private func buildCubies() {
        for gx in -1...1 {
            for gy in -1...1 {
                for gz in -1...1 {
                    if gx == 0 && gy == 0 && gz == 0 { continue }
                    let geo = SCNBox(width: CGFloat(cubieSize), height: CGFloat(cubieSize), length: CGFloat(cubieSize), chamferRadius: chamferRadius)
                    geo.materials = (0..<6).map { _ in
                        let m = SCNMaterial()
                        m.lightingModel = .physicallyBased
                        m.roughness.contents = 0.2
                        m.metalness.contents = 0.05
                        m.diffuse.contents = innerColor
                        return m
                    }
                    let node = SCNNode(geometry: geo)
                    node.position = SCNVector3(Float(gx) * step, Float(gy) * step, Float(gz) * step)
                    node.name = "cubie"
                    cubeGroup.addChildNode(node)
                    cubies.append(Cubie(node: node, gx: gx, gy: gy, gz: gz))
                }
            }
        }
    }

    // ---------- rendering cube state ----------

    func refreshColors() {
        for cubie in cubies {
            let coordFor: [Character: Int] = ["x": cubie.gx, "y": cubie.gy, "z": cubie.gz]
            guard let box = cubie.node.geometry as? SCNBox else { continue }
            for faceName in faceNames {
                let axisSign = faceAxis[faceName]!
                let matIndex = materialIndexForFace[faceName]!
                // A cubie moves between faces as it turns, so every material
                // must be explicitly set every refresh — either to its
                // sticker color or back to plain plastic — never skipped,
                // or a face this cubie used to be on keeps showing its old
                // sticker color forever instead of reverting to black.
                guard coordFor[axisSign.axis] == axisSign.sign else {
                    box.materials[matIndex].diffuse.contents = innerColor
                    continue
                }
                let axes = faceAxes2D[faceName]!
                let pos = SCNVector3(Float(cubie.gx), Float(cubie.gy), Float(cubie.gz))
                let u = Int(dot(pos, axes.right).rounded())
                let v = Int(dot(pos, axes.up).rounded())
                let col = u + 1
                let row = 1 - v
                let letter = cube.face(named: faceName).row(row)[col]
                let color = colorForLetter[letter] ?? .magenta
                box.materials[matIndex].diffuse.contents = color
            }
        }
        isWon = cube.isWon()
    }

    // ---------- moves + animation ----------

    /// Applies a move to the model immediately (no animation) and refreshes
    /// colors — used for scramble/reset/solve-playback where snapping is
    /// preferable to animating dozens of moves.
    func applyMoveInstant(_ move: String) {
        cube.move(move)
        refreshColors()
    }

    func scramble(numMoves: Int = 25) {
        cube.scramble(numMoves: numMoves)
        refreshColors()
    }

    func reset() {
        let fresh = Cube()
        for (letter, dest) in zip(
            [fresh.frontFace, fresh.leftFace, fresh.rightFace, fresh.postFace, fresh.topFace, fresh.bottomFace],
            [cube.frontFace, cube.leftFace, cube.rightFace, cube.postFace, cube.topFace, cube.bottomFace]
        ) {
            dest.setGrid(letter.grid)
        }
        refreshColors()
    }

    private func computeSolveInstructions() -> [SolverStep] {
        let copy = cube.deepCopy()
        let solver = Solver(cube: copy, record: true)
        _ = solver.solve()
        return solver.instructions
    }

    /// Computes the solution and enters step-by-step playback mode: each
    /// call to playCurrentSolveStep() plays exactly one recorded
    /// instruction's moves and advances to the next.
    func beginSolving() {
        let steps = computeSolveInstructions()
        // Entries with no moves are just "reorient the physical cube" notes
        // from the book-solving method (recorded by Solver.spin()) — they
        // don't correspond to anything animatable on our SceneKit cube, so
        // they'd just be a confusing empty step. Only keep entries that
        // actually move something.
        solveEntries = steps.flatMap { step in
            step.entries.filter { !$0.moves.isEmpty }.map { (stepName: step.step, entry: $0) }
        }
        currentSolveIndex = 0
        isSolving = !solveEntries.isEmpty
        manualMovesSinceCheckpoint = []
    }

    /// Called after a manual drag-turn completes while a guided solve is
    /// active. Doesn't revert anything right away — the cube is still
    /// yours to turn — it just remembers the move so the next Next Step
    /// tap can notice the cube isn't where the recorded solution expects
    /// it and put it back first.
    func recordManualTurnDuringSolve(moveCode: String) {
        manualMovesSinceCheckpoint.append(moveCode)
    }

    /// Plays the current step's moves (animated) and advances the index.
    /// No-ops (still calling completion) once every step has been played.
    /// If the cube's been manually turned since the last step, this tap
    /// undoes those turns and surfaces why instead of playing the step —
    /// call it again afterward to actually play the step.
    func playCurrentSolveStep(completion: @escaping () -> Void) {
        guard currentSolveIndex < solveEntries.count else {
            completion()
            return
        }
        guard manualMovesSinceCheckpoint.isEmpty else {
            revertManualTurnsSinceCheckpoint(completion: completion)
            return
        }
        let moves = solveEntries[currentSolveIndex].entry.moves
        playMovesInSequence(moves, index: 0) { [weak self] in
            self?.currentSolveIndex += 1
            completion()
        }
    }

    /// Undoes every manual turn recorded since the last checkpoint (in
    /// reverse order, each inverted) and shows why.
    private func revertManualTurnsSinceCheckpoint(completion: @escaping () -> Void) {
        let displayStep = min(currentSolveIndex + 1, solveEntries.count)
        manualTurnWarning = "Oops! Looks like you turned the cube — restoring to step \(displayStep)."
        let undoMoves = manualMovesSinceCheckpoint.reversed().map(CubeSceneCoordinator.inverseMoveCode)
        manualMovesSinceCheckpoint = []
        playMovesInSequence(undoMoves, index: 0) { [weak self] in
            completion()
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                self?.manualTurnWarning = nil
            }
        }
    }

    /// Plays every remaining step in sequence, one after another, without
    /// waiting for user taps — used by the "Play All" button in AllStepsView.
    /// No-ops if already auto-playing or nothing is left to play.
    func playAllRemainingSteps(completion: @escaping () -> Void = {}) {
        guard !isAutoPlayingAllSteps, currentSolveIndex < solveEntries.count else {
            completion()
            return
        }
        isAutoPlayingAllSteps = true
        playRemainingStepsRecursively { [weak self] in
            self?.isAutoPlayingAllSteps = false
            completion()
        }
    }

    private func playRemainingStepsRecursively(completion: @escaping () -> Void) {
        guard currentSolveIndex < solveEntries.count else {
            completion()
            return
        }
        playCurrentSolveStep { [weak self] in
            self?.playRemainingStepsRecursively(completion: completion)
        }
    }

    /// Plays the previous step's moves in reverse (each inverted) to undo
    /// it, then moves the index back — a mirror image of
    /// playCurrentSolveStep(). No-ops at the start of the sequence.
    func playPreviousSolveStep(completion: @escaping () -> Void) {
        guard currentSolveIndex > 0 else {
            completion()
            return
        }
        let stepIndex = currentSolveIndex - 1
        let undoMoves = solveEntries[stepIndex].entry.moves.reversed().map(CubeSceneCoordinator.inverseMoveCode)
        manualMovesSinceCheckpoint = []
        playMovesInSequence(undoMoves, index: 0) { [weak self] in
            self?.currentSolveIndex = stepIndex
            completion()
        }
    }

    /// "-" and "+" are inverses of each other (a quarter turn one way vs.
    /// the other); "2" (a half turn) is its own inverse.
    private static func inverseMoveCode(_ moveCode: String) -> String {
        let letter = moveCode.first!
        let suffix = moveCode.dropFirst().first!
        let invSuffix: Character = suffix == "-" ? "+" : (suffix == "+" ? "-" : "2")
        return String(letter) + String(invSuffix)
    }

    private func playMovesInSequence(_ moves: [String], index: Int, completion: @escaping () -> Void) {
        guard index < moves.count else {
            completion()
            return
        }
        playMove(moves[index]) { [weak self] in
            self?.playMovesInSequence(moves, index: index + 1, completion: completion)
        }
    }

    func endSolving() {
        isSolving = false
        solveEntries = []
        currentSolveIndex = 0
        isAutoPlayingAllSteps = false
        manualTurnWarning = nil
        manualMovesSinceCheckpoint = []
    }

    /// Animates a face turn: rotates a temporary pivot node containing the
    /// affected cubies, then snaps their grid coordinates + world transforms
    /// to the new canonical positions and hands off to the model (Cube) as
    /// the source of truth for colors — mirrors the web app's performTurn.
    ///
    /// moveCode is Optional to support playing a "2" (180°) move as two
    /// quarter-turn animations sharing one Cube.move() call: pass nil for
    /// the first quarter-turn (visual rotation only, model untouched) and
    /// the real "f2"-style code for the second (applies the full, correct
    /// half-turn semantics exactly once). Every other caller always has a
    /// real move code — drags only ever produce quarter turns.
    func performTurn(rotationAxis: Character, layerCoord: Int, angleSign: Float, moveCode: String?, completion: (() -> Void)? = nil) {
        let axisKey: (Cubie) -> Int = { c in
            switch rotationAxis {
            case "x": return c.gx
            case "y": return c.gy
            default: return c.gz
            }
        }
        let affected = cubies.filter { axisKey($0) == layerCoord }
        let pivot = SCNNode()
        cubeGroup.addChildNode(pivot)
        // pivot is a fresh identity-transform child of cubeGroup, so
        // reparenting here (unlike a reparent onto some arbitrarily
        // transformed node) needs no world-position conversion — each
        // cubie's existing .position already means the same thing under
        // either parent at this instant.
        for c in affected {
            c.node.removeFromParentNode()
            pivot.addChildNode(c.node)
        }

        let axisVec = axisVector(rotationAxis)
        let targetAngle = CGFloat(angleSign) * (.pi / 2)
        let rotate = SCNAction.rotate(by: targetAngle, around: SCNVector3(axisVec.x, axisVec.y, axisVec.z), duration: 0.22)
        rotate.timingMode = .easeOut

        // SCNAction completion handlers aren't guaranteed to run on the main
        // thread — this class is @MainActor (and mutates @Published state),
        // so hop back explicitly rather than assume.
        pivot.runAction(rotate) { [weak self] in
            DispatchQueue.main.async {
                self?.finishTurn(affected: affected, pivot: pivot, rotationAxis: rotationAxis, angleSign: angleSign, moveCode: moveCode)
                completion?()
            }
        }
    }

    /// The bookkeeping a turn ends with, regardless of whether it got there
    /// via an animated pivot rotation or (see below) instantly: snap each
    /// affected cubie's grid coordinate + world transform to its new
    /// position, hand off to Cube as the source of truth, and re-render.
    private func finishTurn(affected: [Cubie], pivot: SCNNode, rotationAxis: Character, angleSign: Float, moveCode: String?) {
        for c in affected {
            let rotated = rotateGridCoord(gx: c.gx, gy: c.gy, gz: c.gz, axis: rotationAxis, angleSign: angleSign)
            c.gx = rotated.gx; c.gy = rotated.gy; c.gz = rotated.gz
            c.node.removeFromParentNode()
            cubeGroup.addChildNode(c.node)
            c.node.position = SCNVector3(Float(rotated.gx) * step, Float(rotated.gy) * step, Float(rotated.gz) * step)
            c.node.rotation = SCNVector4(0, 0, 0, 0)
        }
        pivot.removeFromParentNode()
        if let moveCode { cube.move(moveCode) }
        refreshColors()
    }

    /// Non-animated equivalent of performTurn — same end state, no SCNAction
    /// (and so no dependency on an active render loop), used for fast
    /// solve-playback and for testing the grid-rotation bookkeeping directly.
    func performTurnInstant(rotationAxis: Character, layerCoord: Int, angleSign: Float, moveCode: String?) {
        let axisKey: (Cubie) -> Int = { c in
            switch rotationAxis {
            case "x": return c.gx
            case "y": return c.gy
            default: return c.gz
            }
        }
        let affected = cubies.filter { axisKey($0) == layerCoord }
        let pivot = SCNNode() // never added to the scene — just a bookkeeping placeholder for finishTurn's signature
        finishTurn(affected: affected, pivot: pivot, rotationAxis: rotationAxis, angleSign: angleSign, moveCode: moveCode)
    }

    /// rotationAxis + layerCoord + a base angleSign (matching the "+"
    /// direction) for a move's face letter — the single place this
    /// letter-to-geometry mapping lives, so playMove and tests don't each
    /// reimplement it.
    static func axisLayerAndBaseSign(forFaceLetter letter: Character) -> (axis: Character, layerCoord: Int) {
        switch letter {
        case "r": return ("x", 1)
        case "l": return ("x", -1)
        case "t": return ("y", 1)
        case "b": return ("y", -1)
        case "f": return ("z", 1)
        default: return ("z", -1) // "p"
        }
    }

    /// Plays one notation move (quarter or half turn) as an animated turn,
    /// calling completion once the model and visuals are both fully caught
    /// up. Used for solve-instruction playback.
    func playMove(_ moveCode: String, completion: @escaping () -> Void) {
        let letter = moveCode.first!
        let suffix = moveCode.dropFirst().first!
        let (axis, layerCoord) = CubeSceneCoordinator.axisLayerAndBaseSign(forFaceLetter: letter)
        let baseSign: Float = layerCoord > 0 ? -1 : 1

        if suffix == "2" {
            // Two quarter-turn animations (same direction; sign doesn't
            // matter for 180°), but the model only gets moved once, on the
            // second — see performTurn's moveCode: String? doc comment.
            performTurn(rotationAxis: axis, layerCoord: layerCoord, angleSign: baseSign, moveCode: nil) { [weak self] in
                self?.performTurn(rotationAxis: axis, layerCoord: layerCoord, angleSign: baseSign, moveCode: moveCode, completion: completion)
            }
        } else {
            let angleSign: Float = suffix == "+" ? baseSign : -baseSign
            performTurn(rotationAxis: axis, layerCoord: layerCoord, angleSign: angleSign, moveCode: moveCode, completion: completion)
        }
    }
}

/// Rotating integer grid coordinates by a quarter turn around a world axis
/// (right-hand rule: angleSign > 0 is a positive/counterclockwise-around-
/// +axis rotation, matching SceneKit's convention) — ported from the web
/// app's rotateGridCoord.
func rotateGridCoord(gx: Int, gy: Int, gz: Int, axis: Character, angleSign: Float) -> (gx: Int, gy: Int, gz: Int) {
    switch axis {
    case "x":
        return angleSign > 0 ? (gx, -gz, gy) : (gx, gz, -gy)
    case "y":
        return angleSign > 0 ? (gz, gy, -gx) : (-gz, gy, gx)
    default:
        return angleSign > 0 ? (-gy, gx, gz) : (gy, -gx, gz)
    }
}
