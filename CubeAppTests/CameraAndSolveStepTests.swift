import XCTest
import SceneKit
@testable import CubeApp

@MainActor
final class CameraTests: XCTestCase {
    /// The whole point of switching away from SceneKit's built-in
    /// allowsCameraControl: the camera must ALWAYS be looking straight at
    /// the cube's center, no matter how it's been orbited. Verified by
    /// checking the camera's forward direction is exactly anti-parallel to
    /// its own position vector (i.e. pointed at the origin) after a long,
    /// varied sequence of orbit drags.
    func testCameraAlwaysLooksAtOriginAfterOrbiting() {
        let coordinator = CubeSceneCoordinator()
        let deltas: [(Float, Float)] = [
            (120, 0), (0, 80), (-300, 40), (50, -500), (999, 999), (-999, -999), (0, 0), (17, -43),
        ]
        for (dx, dy) in deltas {
            coordinator.orbitCamera(deltaX: dx, deltaY: dy)

            let pos = coordinator.cameraNode.position
            let toOrigin = SCNVector3(-pos.x, -pos.y, -pos.z)
            let toOriginNorm = normalize(toOrigin)

            // cameraNode.look(at:) points the node's local -Z axis at the
            // target, so worldFront (transform applied to (0,0,-1)) should
            // equal the normalized direction toward the origin.
            let forward = coordinator.cameraNode.worldFront
            XCTAssertEqual(forward.x, toOriginNorm.x, accuracy: 0.001, "dx=\(dx) dy=\(dy)")
            XCTAssertEqual(forward.y, toOriginNorm.y, accuracy: 0.001, "dx=\(dx) dy=\(dy)")
            XCTAssertEqual(forward.z, toOriginNorm.z, accuracy: 0.001, "dx=\(dx) dy=\(dy)")
        }
    }

    func testZoomClampsToConfiguredRange() {
        let coordinator = CubeSceneCoordinator()

        for _ in 0..<200 { coordinator.zoomCamera(incrementalScale: 3.0) } // zoom way, way in
        var radius = length(coordinator.cameraNode.position)
        XCTAssertEqual(radius, coordinator.minCameraRadius, accuracy: 0.01)

        for _ in 0..<200 { coordinator.zoomCamera(incrementalScale: 0.3) } // zoom way, way out
        radius = length(coordinator.cameraNode.position)
        XCTAssertEqual(radius, coordinator.maxCameraRadius, accuracy: 0.01)
    }

    func testZoomIgnoresNonPositiveScale() {
        let coordinator = CubeSceneCoordinator()
        let before = coordinator.cameraNode.position
        coordinator.zoomCamera(incrementalScale: 0)
        coordinator.zoomCamera(incrementalScale: -1)
        let after = coordinator.cameraNode.position
        XCTAssertEqual(before.x, after.x, accuracy: 0.0001)
        XCTAssertEqual(before.y, after.y, accuracy: 0.0001)
        XCTAssertEqual(before.z, after.z, accuracy: 0.0001)
    }

    func testViewingFaceNameStartsAsFrontAndFlipsToPostAfterHalfOrbit() {
        let coordinator = CubeSceneCoordinator()
        XCTAssertEqual(coordinator.viewingFaceName, "Front")

        // orbitCamera's azimuth sensitivity is 0.006 rad/point, so this
        // deltaX is ~π radians — a half orbit, swapping which of
        // front/post is camera-facing.
        coordinator.orbitCamera(deltaX: -524, deltaY: 0)
        XCTAssertEqual(coordinator.viewingFaceName, "Post (Back)")
    }

    func testViewingFaceNameUnaffectedByZoom() {
        let coordinator = CubeSceneCoordinator()
        XCTAssertEqual(coordinator.viewingFaceName, "Front")
        coordinator.zoomCamera(incrementalScale: 2.0)
        XCTAssertEqual(coordinator.viewingFaceName, "Front", "zooming changes distance, not direction")
    }
}

private func normalize(_ v: SCNVector3) -> SCNVector3 {
    let len = length(v)
    return len > 0 ? SCNVector3(v.x / len, v.y / len, v.z / len) : v
}
private func length(_ v: SCNVector3) -> Float {
    (v.x * v.x + v.y * v.y + v.z * v.z).squareRoot()
}

private func inverseMoveCodeForTest(_ moveCode: String) -> String {
    let letter = moveCode.first!
    let suffix = moveCode.dropFirst().first!
    let inv: Character = suffix == "-" ? "+" : (suffix == "+" ? "-" : "2")
    return String(letter) + String(inv)
}

@MainActor
final class SolveStepTests: XCTestCase {
    func testBeginSolvingPopulatesEntriesForAScrambledCube() {
        let coordinator = CubeSceneCoordinator()
        coordinator.scramble(numMoves: 25)
        coordinator.beginSolving()

        XCTAssertTrue(coordinator.isSolving)
        XCTAssertEqual(coordinator.currentSolveIndex, 0)
        XCTAssertFalse(coordinator.solveEntries.isEmpty)

        // The entries' moves are exactly what the recorded solver produced —
        // replaying them all on an independent copy of the pre-solve cube
        // must solve it (same guarantee Solver's own tests already check;
        // this just confirms beginSolving() surfaces that content intact).
        let replay = coordinator.cube.deepCopy()
        // undo nothing needed: cube hasn't been mutated by beginSolving()
        // (it solves a deep copy internally), so replay starts from the
        // same scrambled state the entries were computed from.
        for entry in coordinator.solveEntries {
            for mv in entry.entry.moves { replay.move(mv) }
        }
        XCTAssertTrue(replay.isWon())
    }

    func testBeginSolvingOnAlreadySolvedCubeNeedsNoSteps() {
        let coordinator = CubeSceneCoordinator() // fresh = solved
        coordinator.beginSolving()

        XCTAssertTrue(coordinator.solveEntries.isEmpty)
        XCTAssertFalse(coordinator.isSolving, "nothing to solve — shouldn't show a solve bar with zero steps")
    }

    func testPlayPreviousSolveStepNoOpsAtStart() {
        let coordinator = CubeSceneCoordinator()
        coordinator.scramble(numMoves: 25)
        coordinator.beginSolving()
        XCTAssertEqual(coordinator.currentSolveIndex, 0)

        // Nothing to undo yet — this path returns synchronously (before
        // ever touching SCNAction), so it's safe to assert on immediately.
        var completed = false
        coordinator.playPreviousSolveStep { completed = true }
        XCTAssertTrue(completed)
        XCTAssertEqual(coordinator.currentSolveIndex, 0)
    }

    /// playPreviousSolveStep undoes a step by inverting and reversing its
    /// recorded moves ("-" <-> "+", "2" is its own inverse). The animated
    /// playback itself needs a live SCNAction render loop this headless
    /// test doesn't have, so this checks the same move-inversion math
    /// directly against the model, the way the other solve tests replay
    /// recorded moves without going through playMove/performTurn.
    func testUndoingAStepsMovesExactlyReversesIt() {
        let coordinator = CubeSceneCoordinator()
        coordinator.scramble(numMoves: 25)
        let beforeStep0 = coordinator.cube.getState()

        coordinator.beginSolving()
        XCTAssertFalse(coordinator.solveEntries.isEmpty)
        let moves = coordinator.solveEntries[0].entry.moves
        XCTAssertFalse(moves.isEmpty)

        let replay = coordinator.cube.deepCopy()
        for mv in moves { replay.move(mv) }
        for mv in moves.reversed() { replay.move(inverseMoveCodeForTest(mv)) }

        XCTAssertEqual(replay.getState(), beforeStep0)
    }

    func testPlayAllRemainingStepsNoOpsWhenNothingLeft() {
        let coordinator = CubeSceneCoordinator() // fresh = solved = nothing to play
        var completed = false
        coordinator.playAllRemainingSteps { completed = true }
        XCTAssertTrue(completed)
        XCTAssertFalse(coordinator.isAutoPlayingAllSteps)
    }

    /// Every real instruction text produced by Solver.swift follows
    /// "<description>: <MOVES>" — verify the split against actual entries
    /// from a live solve, not just hand-picked examples, so this can't
    /// silently drift out of sync with how Solver.swift actually formats
    /// text.
    func testSplitOffTrailingMovesMatchesRealSolverInstructions() {
        let coordinator = CubeSceneCoordinator()
        coordinator.scramble(numMoves: 25)
        coordinator.beginSolving()
        XCTAssertFalse(coordinator.solveEntries.isEmpty)

        for (_, entry) in coordinator.solveEntries {
            let (description, moves) = splitOffTrailingMoves(entry.text)
            XCTAssertFalse(description.isEmpty)
            XCTAssertNotNil(moves, "expected every real instruction to have a trailing ': MOVES' segment: \(entry.text)")
        }
    }

    func testSplitOffTrailingMovesFallsBackWhenNoColon() {
        let (description, moves) = splitOffTrailingMoves("no colon in this text")
        XCTAssertEqual(description, "no colon in this text")
        XCTAssertNil(moves)
    }

    func testEndSolvingResetsState() {
        let coordinator = CubeSceneCoordinator()
        coordinator.scramble(numMoves: 25)
        coordinator.beginSolving()
        XCTAssertTrue(coordinator.isSolving)

        coordinator.endSolving()
        XCTAssertFalse(coordinator.isSolving)
        XCTAssertTrue(coordinator.solveEntries.isEmpty)
        XCTAssertEqual(coordinator.currentSolveIndex, 0)
        XCTAssertNil(coordinator.manualTurnWarning)
    }

    /// The warning is set synchronously (before the undo animation's
    /// completion, which never fires in this headless environment — see
    /// the other tests' notes on SCNAction needing a live render loop), so
    /// this only checks the immediate, testable half of the behavior.
    func testManualTurnDuringSolveDoesNotShowWarningUntilNextStepTapped() {
        let coordinator = CubeSceneCoordinator()
        coordinator.scramble(numMoves: 25)
        coordinator.beginSolving()
        XCTAssertNil(coordinator.manualTurnWarning)

        coordinator.recordManualTurnDuringSolve(moveCode: "F+")
        XCTAssertNil(coordinator.manualTurnWarning, "shouldn't interrupt the user right away — only Next Step checks")
    }

    /// Next Step's first job, if the cube's been manually turned since the
    /// last checkpoint, is to undo those turns and explain why — not to
    /// play the step. The warning appearing and currentSolveIndex staying
    /// put (rather than advancing) are both set synchronously before any
    /// animation starts, so both are safe to assert without waiting on
    /// SCNAction completion (see the other tests' notes on that headless
    /// XCTest limitation).
    func testNextStepRevertsManualTurnsInsteadOfAdvancing() {
        let coordinator = CubeSceneCoordinator()
        coordinator.scramble(numMoves: 25)
        coordinator.beginSolving()
        let indexBefore = coordinator.currentSolveIndex
        coordinator.recordManualTurnDuringSolve(moveCode: "F+")

        coordinator.playCurrentSolveStep {}

        XCTAssertNotNil(coordinator.manualTurnWarning)
        XCTAssertTrue(coordinator.manualTurnWarning?.contains("Oops") ?? false)
        XCTAssertEqual(coordinator.currentSolveIndex, indexBefore, "should revert, not advance, on this tap")
    }
}
