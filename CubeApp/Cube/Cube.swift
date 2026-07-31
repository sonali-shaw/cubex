import Foundation

/// Faithful port of cube.py. Reference type (class), matching Python's
/// mutable-object semantics; faces are reassigned in place exactly as the
/// Python version's set_face-style replacement does.
final class Cube {
    var frontFace: Face
    var leftFace: Face
    var rightFace: Face
    var postFace: Face
    var topFace: Face
    var bottomFace: Face

    /// Presolved cube, matching cube.py's default color assignment.
    init() {
        frontFace = Face(value: "w")
        leftFace = Face(value: "g")
        rightFace = Face(value: "b")
        postFace = Face(value: "y")
        topFace = Face(value: "o")
        bottomFace = Face(value: "r")
    }

    /// Cube built from explicit faces — used by deepCopy() and anywhere else
    /// that needs an independent cube seeded with specific face state.
    init(front: Face, left: Face, right: Face, post: Face, top: Face, bottom: Face) {
        frontFace = front
        leftFace = left
        rightFace = right
        postFace = post
        topFace = top
        bottomFace = bottom
    }

    func face(named name: String) -> Face {
        switch name {
        case "front": return frontFace
        case "left": return leftFace
        case "right": return rightFace
        case "post": return postFace
        case "top": return topFace
        case "bottom": return bottomFace
        default: fatalError("unknown face name: \(name)")
        }
    }

    func getState() -> [[[Character]]] {
        [frontFace.grid, leftFace.grid, rightFace.grid, postFace.grid, topFace.grid, bottomFace.grid]
    }

    /// 54-character concatenated string, space-separated per face — same
    /// format/face order as cube.py's get_str_state().
    func getStrState() -> String {
        let faces = [frontFace, leftFace, rightFace, postFace, topFace, bottomFace]
        return faces.map { f in f.grid.flatMap { $0 }.map(String.init).joined() }.joined(separator: " ")
    }

    // ---------- whole-cube reorientations ----------

    func turnRight() {
        let oldFront = frontFace.grid
        let oldPost = postFace.grid
        let oldLeft = leftFace.grid
        let oldRight = rightFace.grid

        frontFace.setGrid(oldRight)
        rightFace.setGrid(oldPost)
        postFace.setGrid(oldLeft)
        leftFace.setGrid(oldFront)

        topFace.turnRight()
        bottomFace.turnLeft()
    }

    func turnLeft() {
        turnRight(); turnRight(); turnRight()
    }

    func turnUp() {
        let oldFront = frontFace.grid
        let oldTop = topFace.grid
        let oldBottom = bottomFace.grid
        let oldPost = postFace.grid

        frontFace.setGrid(oldBottom)
        topFace.setGrid(oldFront)
        postFace.setGrid(oldTop)
        postFace.turnTwo()
        bottomFace.setGrid(oldPost)

        leftFace.turnLeft()
        rightFace.turnRight()
        bottomFace.turnTwo()
    }

    func turnDown() {
        turnUp(); turnUp(); turnUp()
    }

    func turnTwo() {
        turnLeft(); turnLeft()
    }

    // ---------- face turn ----------

    private func turnSideHelper() {
        var topRow2 = topFace.row(2)
        let leftCol2 = leftFace.column(2)
        var bottomRow0 = bottomFace.row(0)
        let rightCol0 = rightFace.column(0)

        bottomRow0.reverse()
        topRow2.reverse()

        frontFace.turnLeft()
        leftFace.setColumn(2, topRow2)
        bottomFace.setRow(0, leftCol2)
        rightFace.setColumn(0, bottomRow0)
        topFace.setRow(2, rightCol0)
    }

    private func turnSide(_ direction: Character) {
        let directionNum: [Character: Int] = ["-": 1, "2": 2, "+": 3]
        guard let count = directionNum[direction] else { return }
        for _ in 0..<count { turnSideHelper() }
    }

    func move(_ move: String) {
        guard move.count == 2 else { return }
        let faceCode = move[move.startIndex]
        let direction = move[move.index(after: move.startIndex)]
        switch faceCode {
        case "r": turnRight(); turnSide(direction); turnLeft()
        case "f": turnSide(direction)
        case "l": turnLeft(); turnSide(direction); turnRight()
        case "b": turnUp(); turnSide(direction); turnDown()
        case "t": turnDown(); turnSide(direction); turnUp()
        case "p": turnTwo(); turnSide(direction); turnTwo()
        default: break
        }
    }

    func isWon() -> Bool {
        for f in [frontFace, leftFace, rightFace, postFace, topFace, bottomFace] {
            let target = f.row(0)[0]
            for row in f.grid {
                for value in row where value != target {
                    return false
                }
            }
        }
        return true
    }

    static let allMoves = [
        "f+", "f-", "f2", "l+", "l-", "l2", "r+", "r-", "r2",
        "b+", "b-", "b2", "t+", "t-", "t2", "p+", "p-", "p2",
    ]

    @discardableResult
    func scramble(numMoves: Int = 25) -> [String] {
        var archive: [String] = []
        for _ in 0..<numMoves {
            let mv = Cube.allMoves.randomElement()!
            move(mv)
            archive.append(mv)
        }
        return archive
    }

    /// Deep copy — every face gets its own independent copy, matching
    /// Python's copy.deepcopy(cube) used throughout the solver's rotation
    /// search (simulating candidate moves without touching the real cube).
    func deepCopy() -> Cube {
        Cube(front: frontFace.copy(), left: leftFace.copy(), right: rightFace.copy(),
             post: postFace.copy(), top: topFace.copy(), bottom: bottomFace.copy())
    }
}
