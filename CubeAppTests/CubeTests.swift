import XCTest
@testable import CubeApp

final class CubeTests: XCTestCase {
    func testFreshCubeIsSolved() {
        let cube = Cube()
        XCTAssertTrue(cube.isWon())
    }

    func testMoveThenItsInverseRestoresSolvedState() {
        for move in Cube.allMoves {
            let cube = Cube()
            cube.move(move)
            if move.hasSuffix("2") {
                cube.move(move) // a double-turn is its own inverse
            } else {
                let inverse = String(move.first!) + (move.hasSuffix("+") ? "-" : "+")
                cube.move(inverse)
            }
            XCTAssertTrue(cube.isWon(), "\(move) followed by its inverse should restore solved state")
        }
    }

    func testQuarterTurnAppliedFourTimesRestoresSolvedState() {
        for move in Cube.allMoves where !move.hasSuffix("2") {
            let cube = Cube()
            for _ in 0..<4 { cube.move(move) }
            XCTAssertTrue(cube.isWon(), "\(move) applied 4 times should restore solved state")
        }
    }

    func testDeepCopyIsIndependent() {
        let cube = Cube()
        cube.scramble(numMoves: 20)
        let copy = cube.deepCopy()
        XCTAssertEqual(cube.getStrState(), copy.getStrState())
        copy.move("f+")
        XCTAssertNotEqual(cube.getStrState(), copy.getStrState(), "mutating the copy must not affect the original")
    }

    /// Cross-language verification: an explicit move sequence (not something
    /// randomly generated in Swift, which wouldn't match Python's RNG) run
    /// through both cube.py and this port must produce identical states.
    /// The fixture below was generated in Python via cube.py's scramble()
    /// and its resulting get_str_state() captured directly — see
    /// generate_cross_check_fixture.py in the Python project for how to
    /// regenerate it if cube.py's move semantics ever change.
    func testMatchesPythonReferenceForFixedScrambleSequences() {
        for fixture in pythonCrossCheckFixtures {
            let cube = Cube()
            for mv in fixture.moves { cube.move(mv) }
            XCTAssertEqual(cube.getStrState(), fixture.expectedState, "mismatch for scramble: \(fixture.moves)")
        }
    }
}
