import XCTest
@testable import CubeApp

final class SolverTests: XCTestCase {
    func testSolvesAlreadySolvedCube() {
        let cube = Cube()
        let solver = Solver(cube: cube)
        XCTAssertTrue(solver.solve())
    }

    /// Mirrors the Python solver's own regression test: many scrambles of
    /// varying depth, each fully solved and verified via isWon().
    func testSolvesManyRandomScrambles() {
        let scrambleLengths = [1, 3, 8, 20, 40, 80, 150]
        var failures: [(Int, Int)] = []
        for i in 0..<300 {
            let cube = Cube()
            let n = scrambleLengths[i % scrambleLengths.count]
            cube.scramble(numMoves: n)
            let solver = Solver(cube: cube)
            let solved = solver.solve()
            if !solved || !cube.isWon() {
                failures.append((i, n))
            }
        }
        XCTAssertTrue(failures.isEmpty, "solver failed on \(failures.count)/300 scrambles: \(failures.prefix(10))")
    }

    /// Cross-check the recording/replay path: flattening every logged
    /// instruction's "moves" and replaying them on a fresh, untouched copy of
    /// the pre-solve cube (no reorientation at all) must also solve it —
    /// this is what the app's solve-instructions panel will actually replay.
    func testRecordedInstructionsReplayToSolved() {
        for i in 0..<100 {
            let cube = Cube()
            cube.scramble(numMoves: [5, 15, 30, 60][i % 4])
            let pristine = cube.deepCopy()

            let solver = Solver(cube: cube, record: true)
            XCTAssertTrue(solver.solve())

            let flatMoves = solver.instructions.flatMap { $0.entries.flatMap { $0.moves } }
            for mv in flatMoves { pristine.move(mv) }
            XCTAssertTrue(pristine.isWon(), "replaying recorded moves on the pristine cube should solve it (scramble #\(i))")
        }
    }
}
