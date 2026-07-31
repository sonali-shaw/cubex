import SwiftUI
import SceneKit

struct CubeSceneView: UIViewRepresentable {
    @ObservedObject var coordinator: CubeSceneCoordinator

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = coordinator.scene
        view.pointOfView = coordinator.cameraNode
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        // Camera orbit/zoom are handled entirely by our own gesture
        // recognizers below (see CubeSceneCoordinator's spherical camera) —
        // SceneKit's built-in allowsCameraControl doesn't guarantee staying
        // centered on the cube, so we don't use it at all.

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(CubeGestureHandler.handlePan(_:)))
        pan.delegate = context.coordinator
        view.addGestureRecognizer(pan)

        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(CubeGestureHandler.handlePinch(_:)))
        pinch.delegate = context.coordinator
        view.addGestureRecognizer(pinch)

        context.coordinator.sceneView = view
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    func makeCoordinator() -> CubeGestureHandler {
        CubeGestureHandler(cubeCoordinator: coordinator)
    }
}

/// Two gestures on the same view: a one-finger pan that's either a face
/// turn (drag started on a cubie) or a background orbit (drag started on
/// empty space), and a pinch to zoom. Ported from the web app's
/// pointerdown/pointermove handlers for the face-turn part; orbit/zoom are
/// this app's own addition, driving CubeSceneCoordinator's spherical camera
/// directly rather than any SceneKit built-in.
@MainActor
final class CubeGestureHandler: NSObject, UIGestureRecognizerDelegate {
    let cubeCoordinator: CubeSceneCoordinator
    weak var sceneView: SCNView?

    private enum DragState {
        case faceTurn(cubie: Cubie, hitAxis: Character, hitPointWorld: SCNVector3, resolved: Bool)
        case orbiting
    }
    private var dragState: DragState?
    private let dragThreshold: CGFloat = 8

    init(cubeCoordinator: CubeSceneCoordinator) {
        self.cubeCoordinator = cubeCoordinator
    }

    // Two independent gesture recognizers on the same view (pan + pinch) —
    // without this, UIKit's default exclusivity would let one silently
    // starve the other.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }

    // ---------- pan: face turn or background orbit ----------

    @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let view = sceneView else { return }

        switch gesture.state {
        case .began:
            beginDrag(at: gesture.location(in: view), in: view)

        case .changed:
            continueDrag(gesture, in: view)

        case .ended, .cancelled, .failed:
            dragState = nil

        default:
            break
        }
    }

    private func beginDrag(at location: CGPoint, in view: SCNView) {
        guard !cubeCoordinator.busy else { return }
        let hits = view.hitTest(location, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.closest.rawValue])
        // faceIndex is a triangle index; SCNBox groups 2 triangles per
        // material face, in the order verified by SCNBoxMaterialOrderTests.
        if let hit = hits.first(where: { $0.node.name == "cubie" }),
           let faceName = faceForMaterialIndex[hit.faceIndex / 2],
           let cubie = cubeCoordinator.cubies.first(where: { $0.node === hit.node }) {
            let axisSign = faceAxis[faceName]!
            dragState = .faceTurn(cubie: cubie, hitAxis: axisSign.axis, hitPointWorld: hit.worldCoordinates, resolved: false)
        } else {
            dragState = .orbiting
        }
    }

    private func continueDrag(_ gesture: UIPanGestureRecognizer, in view: SCNView) {
        switch dragState {
        case .some(.faceTurn(let cubie, let hitAxis, let hitPointWorld, let resolved)):
            guard !resolved else { return }
            let translation = gesture.translation(in: view)
            guard hypot(translation.x, translation.y) >= dragThreshold else { return }
            dragState = .faceTurn(cubie: cubie, hitAxis: hitAxis, hitPointWorld: hitPointWorld, resolved: true)
            resolveFaceTurn(cubie: cubie, hitAxis: hitAxis, hitPointWorld: hitPointWorld, translation: translation, in: view)

        case .some(.orbiting):
            // Incremental delta since the last call, not the total drag —
            // reset after reading so next call gives just this frame's move.
            let translation = gesture.translation(in: view)
            cubeCoordinator.orbitCamera(deltaX: Float(translation.x), deltaY: Float(translation.y))
            gesture.setTranslation(.zero, in: view)

        case .none:
            break
        }
    }

    private func resolveFaceTurn(cubie: Cubie, hitAxis: Character, hitPointWorld: SCNVector3, translation: CGPoint, in view: SCNView) {
        let cubieCoordFor: (Character) -> Int = { axis in
            switch axis {
            case "x": return cubie.gx
            case "y": return cubie.gy
            default: return cubie.gz
            }
        }
        let projector: (SCNVector3) -> (x: Float, y: Float) = { worldPoint in
            let p = view.projectPoint(worldPoint)
            return (Float(p.x), Float(p.y))
        }

        guard let interpretation = interpretDrag(
            hitAxis: hitAxis,
            hitPointWorld: hitPointWorld,
            cubieCoordFor: cubieCoordFor,
            mouseDelta: (dx: Float(translation.x), dy: Float(translation.y)),
            projectToScreen: projector
        ) else {
            return // middle-slice drag — not a supported move; just let it fizzle like the web app does
        }

        // solveEntries is a fixed move sequence recorded once, up front,
        // from the pre-solve scramble — a manual turn here would desync
        // the live cube from it. Let the turn happen freely (it's the
        // cube in front of you) but remember it; CubeSceneCoordinator
        // checks for and undoes any of these the next time Next Step is
        // tapped, rather than interrupting the user right away.
        let wasSolving = cubeCoordinator.isSolving
        let moveCode = interpretation.moveCode

        cubeCoordinator.busy = true
        cubeCoordinator.performTurn(
            rotationAxis: interpretation.rotationAxis,
            layerCoord: interpretation.layerCoord,
            angleSign: interpretation.angleSign,
            moveCode: moveCode
        ) { [weak self] in
            guard let self else { return }
            if wasSolving {
                self.cubeCoordinator.recordManualTurnDuringSolve(moveCode: moveCode)
            }
            self.cubeCoordinator.busy = false
        }
    }

    // ---------- pinch: zoom ----------

    @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        guard gesture.state == .changed else { return }
        cubeCoordinator.zoomCamera(incrementalScale: Float(gesture.scale))
        gesture.scale = 1 // reset for the next incremental delta
    }
}
