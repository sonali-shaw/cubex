import XCTest
import SceneKit
@testable import CubeApp

@MainActor
final class ProjectionTests: XCTestCase {
    /// SCNView.projectPoint returns coordinates in the view's own coordinate
    /// system, which on iOS is y-down (like UIKit/touch coordinates) — this
    /// confirms that empirically against a real camera/view rather than
    /// assuming it matches Three.js's y-up NDC convention the web app had to
    /// flip manually.
    func testProjectPointYDirectionIsDown() {
        let coordinator = CubeSceneCoordinator()
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
        view.scene = coordinator.scene
        view.pointOfView = coordinator.cameraNode
        view.layoutIfNeeded()

        let worldUp = SCNVector3(0, 1, 0)
        let worldDown = SCNVector3(0, -1, 0)
        let pUp = view.projectPoint(worldUp)
        let pDown = view.projectPoint(worldDown)
        XCTAssertLessThan(pUp.y, pDown.y, "world +y should project to a smaller screen y (higher on screen) than world -y")
    }
}

@MainActor
final class DragInterpretationTests: XCTestCase {
    private func makeProjector() -> (SCNVector3) -> (x: Float, y: Float) {
        let coordinator = CubeSceneCoordinator()
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
        view.scene = coordinator.scene
        view.pointOfView = coordinator.cameraNode
        view.layoutIfNeeded()
        return { worldPoint in
            let p = view.projectPoint(worldPoint)
            return (Float(p.x), Float(p.y))
        }
    }

    /// Reversing the drag direction at the same hit point must reverse the
    /// resulting turn direction (+/-), never change which face/layer turns.
    func testOppositeDragDirectionsProduceOppositeTurnDirection() {
        let projector = makeProjector()
        // Top-right-front corner cubie: neither coordinate is 0, so both a
        // horizontal drag (-> rotates around y, layer=1) and a vertical
        // drag (-> rotates around x, layer=1) land on a real outer layer,
        // not the unsupported middle slice.
        let hitPoint = SCNVector3(1, 1, 1)
        let coordFor: (Character) -> Int = { axis in
            switch axis { case "x": return 1; case "y": return 1; default: return 1 }
        }

        let forward = interpretDrag(hitAxis: "z", hitPointWorld: hitPoint, cubieCoordFor: coordFor, mouseDelta: (dx: 40, dy: 0), projectToScreen: projector)
        let backward = interpretDrag(hitAxis: "z", hitPointWorld: hitPoint, cubieCoordFor: coordFor, mouseDelta: (dx: -40, dy: 0), projectToScreen: projector)

        XCTAssertNotNil(forward)
        XCTAssertNotNil(backward)
        XCTAssertEqual(forward!.rotationAxis, backward!.rotationAxis)
        XCTAssertEqual(forward!.layerCoord, backward!.layerCoord)
        XCTAssertNotEqual(forward!.moveCode, backward!.moveCode, "opposite drags must produce opposite move directions")
        XCTAssertEqual(String(forward!.moveCode.dropLast()), String(backward!.moveCode.dropLast()), "the face letter must stay the same")
    }

    func testOppositeDragDirectionsVertically() {
        let projector = makeProjector()
        let hitPoint = SCNVector3(1, 0.3, 1)
        let coordFor: (Character) -> Int = { axis in
            switch axis { case "x": return 1; case "y": return 0; default: return 1 }
        }
        let up = interpretDrag(hitAxis: "z", hitPointWorld: hitPoint, cubieCoordFor: coordFor, mouseDelta: (dx: 0, dy: 40), projectToScreen: projector)
        let down = interpretDrag(hitAxis: "z", hitPointWorld: hitPoint, cubieCoordFor: coordFor, mouseDelta: (dx: 0, dy: -40), projectToScreen: projector)

        XCTAssertNotNil(up)
        XCTAssertNotNil(down)
        XCTAssertEqual(up!.rotationAxis, down!.rotationAxis)
        XCTAssertEqual(up!.layerCoord, down!.layerCoord)
        XCTAssertNotEqual(up!.moveCode, down!.moveCode)
    }

    /// A drag on the middle slice (layer coordinate 0 along the would-be
    /// rotation axis) isn't a supported move on a 3x3 — must return nil, not
    /// crash or fabricate a move.
    func testMiddleSliceDragReturnsNil() {
        let projector = makeProjector()
        let hitPoint = SCNVector3(0, 0.3, 1) // front face, MIDDLE column (gx=0)
        let coordFor: (Character) -> Int = { axis in
            switch axis { case "x": return 0; case "y": return 0; default: return 1 }
        }
        // A horizontal drag here would want to rotate around y with layerCoord
        // from the x=0 middle column -- not a real move.
        let result = interpretDrag(hitAxis: "z", hitPointWorld: hitPoint, cubieCoordFor: coordFor, mouseDelta: (dx: 40, dy: 0), projectToScreen: projector)
        XCTAssertNil(result)
    }

    /// End-to-end sanity: performing the turn interpretDrag comes up with
    /// for a given drag must actually match applying that exact move code
    /// directly via Cube.move — i.e. the 3D animation path and the plain
    /// notation path must agree on what a given drag physically does.
    func testInterpretedMoveMatchesDirectCubeMove() throws {
        let coordinator = CubeSceneCoordinator()
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
        view.scene = coordinator.scene
        view.pointOfView = coordinator.cameraNode
        view.layoutIfNeeded()
        let projector: (SCNVector3) -> (x: Float, y: Float) = { worldPoint in
            let p = view.projectPoint(worldPoint)
            return (Float(p.x), Float(p.y))
        }

        coordinator.cube.scramble(numMoves: 15)
        let expected = coordinator.cube.deepCopy()

        let hitPoint = SCNVector3(1, 1, 1)
        let coordFor: (Character) -> Int = { axis in
            switch axis { case "x": return 1; case "y": return 1; default: return 1 }
        }
        guard let interpretation = interpretDrag(hitAxis: "z", hitPointWorld: hitPoint, cubieCoordFor: coordFor, mouseDelta: (dx: 40, dy: 0), projectToScreen: projector) else {
            XCTFail("expected a move")
            return
        }
        expected.move(interpretation.moveCode)

        // Instant (non-animated) path: SCNAction needs an active render loop
        // to progress, which an unpresented, offscreen SCNView in a plain
        // XCTest doesn't have — this exercises the identical grid-rotation
        // bookkeeping without depending on that.
        coordinator.performTurnInstant(rotationAxis: interpretation.rotationAxis, layerCoord: interpretation.layerCoord, angleSign: interpretation.angleSign, moveCode: interpretation.moveCode)

        XCTAssertEqual(coordinator.cube.getStrState(), expected.getStrState())
    }

    /// Stress test: apply many quarter-turn moves directly via
    /// performTurnInstant (bypassing drag interpretation, since this is
    /// about the grid-rotation bookkeeping, not gesture math), and after
    /// every single move verify (a) the 26 cubies still occupy 26 distinct
    /// positions — a collision would mean rotateGridCoord is corrupting the
    /// layout — and (b) the coordinator's Cube model matches an
    /// independently-updated reference Cube move-for-move.
    ///
    /// Restricted to quarter turns (+/-, not 2): performTurnInstant animates
    /// exactly one quarter turn per call and calls cube.move(moveCode) once
    /// at the end, so a "2" move would need two grid-rotation passes against
    /// a single cube.move("f2") call — a real distinction, but a separate
    /// concern from what this test is checking, and quarter turns are all
    /// the drag gesture ever produces in practice anyway.
    func testGridBookkeepingStaysConsistentAcrossManyMoves() {
        let coordinator = CubeSceneCoordinator()
        let reference = Cube()
        let quarterTurnMoves = Cube.allMoves.filter { !$0.hasSuffix("2") }

        for i in 0..<200 {
            let mv = quarterTurnMoves[i % quarterTurnMoves.count]
            let (axis, layerCoord) = CubeSceneCoordinator.axisLayerAndBaseSign(forFaceLetter: mv.first!)
            let suffix = mv.dropFirst().first!
            let baseSign: Float = layerCoord > 0 ? -1 : 1
            let angleSign: Float = suffix == "+" ? baseSign : -baseSign

            reference.move(mv)
            coordinator.performTurnInstant(rotationAxis: axis, layerCoord: layerCoord, angleSign: angleSign, moveCode: mv)

            let positions = Set(coordinator.cubies.map { "\($0.gx),\($0.gy),\($0.gz)" })
            XCTAssertEqual(positions.count, 26, "move #\(i) (\(mv)): expected 26 distinct cubie positions, got \(positions.count)")
            XCTAssertEqual(coordinator.cube.getStrState(), reference.getStrState(), "move #\(i) (\(mv)): coordinator's cube diverged from reference")
        }
    }

    /// "2" moves need two quarter-turn grid rotations paired with exactly
    /// one Cube.move() call (see performTurn's moveCode: String? doc
    /// comment) — this is the same nil-then-real-code pattern playMove()
    /// uses, exercised here via performTurnInstant so it doesn't depend on
    /// SCNAction completing.
    func testHalfTurnMoveKeepsGridAndModelInSync() {
        for mv in Cube.allMoves.filter({ $0.hasSuffix("2") }) {
            let coordinator = CubeSceneCoordinator()
            let reference = Cube()
            let (axis, layerCoord) = CubeSceneCoordinator.axisLayerAndBaseSign(forFaceLetter: mv.first!)
            let baseSign: Float = layerCoord > 0 ? -1 : 1

            reference.move(mv)
            coordinator.performTurnInstant(rotationAxis: axis, layerCoord: layerCoord, angleSign: baseSign, moveCode: nil)
            coordinator.performTurnInstant(rotationAxis: axis, layerCoord: layerCoord, angleSign: baseSign, moveCode: mv)

            let positions = Set(coordinator.cubies.map { "\($0.gx),\($0.gy),\($0.gz)" })
            XCTAssertEqual(positions.count, 26, "\(mv): expected 26 distinct cubie positions")
            XCTAssertEqual(coordinator.cube.getStrState(), reference.getStrState(), "\(mv): coordinator's cube diverged from reference")
        }
    }
}
