import XCTest
import SceneKit
@testable import CubeApp

@MainActor
final class RefreshColorsTests: XCTestCase {
    /// Regression test: refreshColors() must explicitly set every material
    /// on every refresh, not just the ones currently showing a sticker —
    /// otherwise a face a cubie used to be on keeps showing its old sticker
    /// color forever after a turn moves it away, instead of reverting to
    /// plain black plastic.
    func testNonStickerFacesRevertToInnerColorAfterATurn() {
        let coordinator = CubeSceneCoordinator()

        // Turning the right layer moves several cubies off the top/bottom
        // layers they started on (and vice versa) — after the turn, every
        // face each cubie ISN'T currently on must be plain inner color.
        coordinator.performTurnInstant(rotationAxis: "x", layerCoord: 1, angleSign: -1, moveCode: "r+")

        for cubie in coordinator.cubies {
            guard let box = cubie.node.geometry as? SCNBox else { continue }
            let coordFor: [Character: Int] = ["x": cubie.gx, "y": cubie.gy, "z": cubie.gz]
            for faceName in faceNames {
                let axisSign = faceAxis[faceName]!
                let matIndex = materialIndexForFace[faceName]!
                let isOnThatFace = coordFor[axisSign.axis] == axisSign.sign
                let shownColor = box.materials[matIndex].diffuse.contents as? UIColor
                if !isOnThatFace {
                    XCTAssertEqual(shownColor, innerColor, "cubie (\(cubie.gx),\(cubie.gy),\(cubie.gz)) face \(faceName): not on this face but showing a non-inner color")
                }
            }
        }
    }

    /// Same check repeated across many turns, to catch any drift that only
    /// shows up after several moves rather than just the first one.
    func testNonStickerFacesStayCorrectAcrossManyTurns() {
        let coordinator = CubeSceneCoordinator()
        let quarterTurnMoves = Cube.allMoves.filter { !$0.hasSuffix("2") }

        for i in 0..<60 {
            let mv = quarterTurnMoves[i % quarterTurnMoves.count]
            let (axis, layerCoord) = CubeSceneCoordinator.axisLayerAndBaseSign(forFaceLetter: mv.first!)
            let suffix = mv.dropFirst().first!
            let baseSign: Float = layerCoord > 0 ? -1 : 1
            let angleSign: Float = suffix == "+" ? baseSign : -baseSign
            coordinator.performTurnInstant(rotationAxis: axis, layerCoord: layerCoord, angleSign: angleSign, moveCode: mv)

            for cubie in coordinator.cubies {
                guard let box = cubie.node.geometry as? SCNBox else { continue }
                let coordFor: [Character: Int] = ["x": cubie.gx, "y": cubie.gy, "z": cubie.gz]
                for faceName in faceNames {
                    let axisSign = faceAxis[faceName]!
                    let matIndex = materialIndexForFace[faceName]!
                    guard coordFor[axisSign.axis] != axisSign.sign else { continue }
                    let shownColor = box.materials[matIndex].diffuse.contents as? UIColor
                    XCTAssertEqual(shownColor, innerColor, "move #\(i) (\(mv)): cubie (\(cubie.gx),\(cubie.gy),\(cubie.gz)) face \(faceName) has a stale sticker color")
                }
            }
        }
    }
}
