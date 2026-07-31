import Foundation

/// A single 3x3 face of colored stickers. Faithful port of face.py.
///
/// Reference type (class) to match the Python original's mutable,
/// shared-reference semantics — Face instances get passed around and
/// mutated in place (e.g. cube.py's turn_side_helper reads several faces'
/// rows/columns before any of them are reassigned).
final class Face {
    private(set) var grid: [[Character]]

    init(value: Character) {
        grid = [[Character]](repeating: [Character](repeating: value, count: 3), count: 3)
    }

    init(grid: [[Character]]) {
        precondition(grid.count == 3 && grid.allSatisfy { $0.count == 3 }, "Face grid must be 3x3")
        self.grid = grid
    }

    func row(_ index: Int) -> [Character] {
        grid[index]
    }

    func column(_ index: Int) -> [Character] {
        [grid[0][index], grid[1][index], grid[2][index]]
    }

    func setGrid(_ newGrid: [[Character]]) {
        grid = newGrid
    }

    func setRow(_ index: Int, _ values: [Character]) {
        grid[index] = values
    }

    func setColumn(_ index: Int, _ values: [Character]) {
        for i in 0..<3 {
            grid[i][index] = values[i]
        }
    }

    func turnLeft() {
        let old = grid
        setRow(0, [old[0][2], old[1][2], old[2][2]])
        setRow(1, [old[0][1], old[1][1], old[2][1]])
        setRow(2, [old[0][0], old[1][0], old[2][0]])
    }

    func turnRight() {
        for _ in 0..<3 { turnLeft() }
    }

    func turnTwo() {
        for _ in 0..<2 { turnLeft() }
    }

    /// Swift arrays are value-type/copy-on-write, so wrapping the current
    /// grid in a new Face is already a fully independent deep copy — used by
    /// Cube.deepCopy() for the solver's rotation-search simulation.
    func copy() -> Face {
        Face(grid: grid)
    }
}
