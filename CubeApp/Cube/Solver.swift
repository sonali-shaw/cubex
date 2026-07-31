import Foundation

/// Whole-cube reorientations. `.none` means "don't spin" — kept as an
/// explicit case (rather than Optional<Spin>) so it can key dictionaries the
/// same way solver.py's "none" string does.
enum Spin: Hashable {
    case none, turnRight, turnLeft, turnTwo
}

let allSpins: [Spin] = [.none, .turnRight, .turnLeft, .turnTwo]

/// Which whole-cube spin brings a given physical direction to the front.
/// (empirically verified in the Python project: turn_right()->RIGHT becomes
/// front, turn_left()->LEFT becomes front, turn_two()->POST becomes front.)
let undoSpin: [Spin: Spin] = [.none: .none, .turnRight: .turnLeft, .turnLeft: .turnRight, .turnTwo: .turnTwo]

extension Cube {
    func apply(spin: Spin) {
        switch spin {
        case .none: break
        case .turnRight: turnRight()
        case .turnLeft: turnLeft()
        case .turnTwo: turnTwo()
        }
    }
}

/// Empirically-derived permutation of named corner positions induced by each
/// whole-cube spin. Used only for the "desired top-corner cube is sitting at
/// a different top-corner slot" case in step 2, and for aligning bottom-
/// corner exchange pairs in step 4.
let cornerPerm: [Spin: [String: String]] = [
    .turnRight: ["FRT": "FLT", "FLT": "LPT", "PRT": "FRT", "LPT": "PRT",
                 "BFL": "BLP", "BFR": "BFL", "BLP": "BPR", "BPR": "BFR"],
    .turnLeft: ["FRT": "PRT", "FLT": "FRT", "PRT": "LPT", "LPT": "FLT",
                "BFL": "BFR", "BFR": "BPR", "BLP": "BFL", "BPR": "BLP"],
    .turnTwo: ["FRT": "LPT", "FLT": "PRT", "PRT": "FLT", "LPT": "FRT",
               "BFL": "BPR", "BFR": "BLP", "BLP": "BFR", "BPR": "BFL"],
]

/// What each spin does to a move LETTER: relabel[spin][newLabel] = oldLabel,
/// i.e. "move newLabel" (issued after spinning) has the identical physical
/// effect as "move oldLabel" issued with no spin at all. This lets
/// replay/animation skip whole-cube reorientation entirely.
let relabel: [Spin: [Character: Character]] = [
    .turnRight: ["f": "r", "r": "p", "p": "l", "l": "f", "t": "t", "b": "b"],
    .turnLeft: ["f": "l", "l": "p", "p": "r", "r": "f", "t": "t", "b": "b"],
    .turnTwo: ["f": "p", "p": "f", "r": "l", "l": "r", "t": "t", "b": "b"],
]

let spinDescription: [Spin: String?] = [
    .none: nil,
    .turnRight: "Rotate the entire cube in your hands so the right face becomes the front face.",
    .turnLeft: "Rotate the entire cube in your hands so the left face becomes the front face.",
    .turnTwo: "Rotate the entire cube in your hands so the post (back) face becomes the front face.",
]

/// A single recorded book-style instruction line, with the equivalent
/// no-reorientation-needed move list for replay/animation.
struct SolverInstruction {
    var text: String
    var moves: [String]
}

struct SolverStep {
    var step: String
    var entries: [SolverInstruction] = []
}

/// Implements the 5-step layer-by-layer method from James G. Nourse's "The
/// Simple Solution to Rubik's Cube", expressed using Cube's own move()
/// notation. Faithful port of solver.py — see that file's docstring for the
/// full rationale behind the simulated-rotation-search approach used for
/// steps 4/5 instead of transcribing the book's pattern diagrams.
final class Solver {
    let cube: Cube
    let record: Bool
    private(set) var instructions: [SolverStep] = []
    private var spinStack: [Spin] = []
    private var currentStepIndex: Int?

    init(cube: Cube, record: Bool = false) {
        self.cube = cube
        self.record = record
    }

    // ---------- low-level helpers ----------

    private func beginStep(_ name: String) {
        guard record else { return }
        instructions.append(SolverStep(step: name))
        currentStepIndex = instructions.count - 1
    }

    private func toOriginalFrame(_ move: String) -> String {
        var letter = move[move.startIndex]
        let suffix = String(move.dropFirst())
        for spinName in spinStack.reversed() where spinName != .none {
            letter = relabel[spinName]![letter]!
        }
        return String(letter) + suffix
    }

    private func log(_ text: String, _ movesStr: String) {
        guard record, let idx = currentStepIndex else { return }
        let physical = movesStr.split(separator: " ").map { toOriginalFrame(String($0)) }
        instructions[idx].entries.append(SolverInstruction(text: text, moves: physical))
    }

    func apply(_ sequence: String, note: String? = nil) {
        for mv in sequence.split(separator: " ") {
            cube.move(String(mv))
        }
        log(note ?? sequence.uppercased(), sequence)
    }

    func spin(_ name: Spin) {
        if name != .none { cube.apply(spin: name) }
        if record {
            spinStack.append(name)
            if name != .none, let text = spinDescription[name] ?? nil, let idx = currentStepIndex {
                instructions[idx].entries.append(SolverInstruction(text: text, moves: []))
            }
        }
    }

    func unspin(_ name: Spin) {
        let undo = undoSpin[name]!
        if undo != .none { cube.apply(spin: undo) }
        if record { spinStack.removeLast() }
    }

    func cell(_ face: String, _ row: Int, _ col: Int) -> Character {
        cube.face(named: face).row(row)[col]
    }

    func center(_ face: String) -> Character {
        cube.face(named: face).row(1)[1]
    }

    func findEdge(_ colors: Set<Character>) -> String {
        for (name, cells) in edgePositions {
            let vals = Set(cells.map { cell($0.face, $0.row, $0.col) })
            if vals == colors { return name }
        }
        fatalError("edge with colors \(colors) not found")
    }

    func findCorner(_ colors: Set<Character>) -> String {
        for (name, cells) in cornerPositions {
            let vals = Set(cells.map { cell($0.face, $0.row, $0.col) })
            if vals == colors { return name }
        }
        fatalError("corner with colors \(colors) not found")
    }

    // ---------- STEP 1: top edges (FT, LT, PT, RT) ----------

    static let moveToFT: [String: String] = [
        "RT": "r- f-",
        "PT": "t+ r- t- f-",
        "LT": "l+ f+",
        "FR": "f-",
        "PR": "r2 f- r2",
        "LP": "l2 f+ l2",
        "FL": "f+",
        "BF": "f2",
        "BR": "b- f2",
        "BP": "b2 f2",
        "BL": "b+ f2",
    ]

    func solveTopEdges() {
        beginStep("STEP 1: TOP EDGES (FT, LT, PT, RT)")
        let topColor = center("top")
        for spinName in allSpins {
            spin(spinName)
            let sideColor = center("front")
            placeTopEdge([sideColor, topColor], sideColor: sideColor)
            unspin(spinName)
        }
    }

    private func placeTopEdge(_ colors: Set<Character>, sideColor: Character) {
        let pos = findEdge(colors)
        if pos != "FT" {
            let seq = Solver.moveToFT[pos]!
            apply(seq, note: "Locate the desired edge cube; it is at \(pos). Move \(pos) to FT: \(seq.uppercased())")
        }
        if cell("front", 0, 1) != sideColor {
            apply("f- t+ l- t-", note: "The FT cube is incorrectly oriented. Orient FT: F- T+ L- T-")
        }
    }

    // ---------- STEP 2: top corners (FLT, FRT, LPT, PRT) ----------

    func solveTopCorners() {
        beginStep("STEP 2: TOP CORNERS (FLT, FRT, LPT, PRT)")
        for spinName in allSpins {
            spin(spinName)
            let colors: Set<Character> = [center("front"), center("right"), center("top")]
            placeTopCorner(colors)
            unspin(spinName)
        }
    }

    private func placeTopCorner(_ colors: Set<Character>) {
        var pos = findCorner(colors)
        if ["FLT", "PRT", "LPT"].contains(pos) {
            let nested = ([Spin.turnRight, .turnLeft, .turnTwo]).first { cornerPerm[$0]![pos] == "FRT" }!
            spin(nested)
            apply("r- b- r+", note: "The desired cube is on the T face. Move FRT to BFL: R- B- R+")
            unspin(nested)
            pos = findCorner(colors)
        }
        if pos != "FRT" {
            var aligned = false
            for _ in 0..<4 {
                pos = findCorner(colors)
                if pos == "BFR" {
                    apply("r- b- r+", note: "Rotate the B face until the desired cube is at BFR. Move BFR to FRT: R- B- R+")
                    aligned = true
                    break
                }
                apply("b+", note: "Rotate the B face: B+")
            }
            if !aligned { fatalError("could not align top corner \(colors) on B face") }
        }
        fixTopCornerOrientation(colors)
    }

    private func fixTopCornerOrientation(_ colors: Set<Character>) {
        let frontC = center("front"), rightC = center("right"), topC = center("top")
        for _ in 0..<4 {
            if cell("front", 0, 2) == frontC && cell("right", 0, 0) == rightC && cell("top", 2, 2) == topC {
                return
            }
            apply("r- b2 r+ f+ b2 f-", note: "The FRT cube is incorrectly oriented. Orient FRT: R- B2 R+ F+ B2 F-")
        }
        fatalError("failed to orient top corner \(colors)")
    }

    // ---------- STEP 3: vertical edges (FL, FR, LP, PR) ----------

    static let nestedSpinForFR: [String: Spin] = ["FL": .turnLeft, "LP": .turnTwo, "PR": .turnRight]

    func solveVerticalEdges() {
        beginStep("STEP 3: VERTICAL EDGES (FL, FR, LP, PR)")
        for spinName in allSpins {
            spin(spinName)
            let frontC = center("front"), rightC = center("right")
            placeVerticalEdge(frontC: frontC, rightC: rightC)
            unspin(spinName)
        }
    }

    private func placeVerticalEdge(frontC: Character, rightC: Character) {
        let colors: Set<Character> = [frontC, rightC]
        var pos = findEdge(colors)
        if ["FL", "LP", "PR"].contains(pos) {
            let nested = Solver.nestedSpinForFR[pos]!
            spin(nested)
            apply("r- b+ r+ b+ f+ b- f-", note: "The desired cube is not on the B face. Drop FR to B face (BP): R- B+ R+ B+ F+ B- F-")
            unspin(nested)
            pos = findEdge(colors)
        }
        if pos != "FR" {
            var aligned = false
            for _ in 0..<4 {
                pos = findEdge(colors)
                if pos == "BR" {
                    apply("b+ f+ b- f- b- r- b+ r+", note: "Colors match on the R face. Move BR to FR: B+ F+ B- F- B- R- B+ R+")
                    aligned = true
                    break
                }
                if pos == "BF" {
                    apply("b- r- b+ r+ b+ f+ b- f-", note: "Colors match on the F face. Move BF to FR: B- R- B+ R+ B+ F+ B- F-")
                    aligned = true
                    break
                }
                apply("b+", note: "Rotate the B face: B+")
            }
            if !aligned { fatalError("could not align vertical edge \(colors) on B face") }
        }
        fixVerticalEdgeOrientation(frontC: frontC, rightC: rightC)
    }

    private func fixVerticalEdgeOrientation(frontC: Character, rightC: Character) {
        for _ in 0..<3 {
            if cell("front", 1, 2) == frontC && cell("right", 1, 0) == rightC { return }
            apply(
                "r- b+ r+ b+ f+ b- f- b+ r- b+ r+ b+ f+ b- f-",
                note: "The FR cube is incorrectly oriented. Orient FR (all 15 moves): "
                    + "R- B+ R+ B+ F+ B- F- B+ R- B+ R+ B+ F+ B- F-"
            )
        }
        fatalError("failed to orient vertical edge {front:\(frontC), right:\(rightC)}")
    }

    // ---------- STEP 4: bottom corners (all 4 at once) ----------

    private func bottomCornersPositionedCount() -> Int {
        var count = 0
        for (name, cells) in cornerPositions where name.hasPrefix("B") {
            let colors = Set(cells.map { center($0.face) })
            let actual = Set(cells.map { cell($0.face, $0.row, $0.col) })
            if colors == actual { count += 1 }
        }
        return count
    }

    private func bottomCornersOriented(_ cube: Cube) -> Bool {
        let bottomColor = cube.bottomFace.row(1)[1]
        for (r, c) in [(0, 0), (0, 2), (2, 0), (2, 2)] {
            if cube.bottomFace.row(r)[c] != bottomColor { return false }
        }
        return true
    }

    static let adjacentCornerPairs: [Set<String>] = [
        ["BFL", "BFR"], ["BFR", "BPR"], ["BPR", "BLP"], ["BLP", "BFL"],
    ]

    func solveBottomCorners() {
        beginStep("STEP 4: BOTTOM CORNERS (BFL, BFR, BLP, BPR)")
        var positioned = false
        for _ in 0..<4 {
            if bottomCornersPositionedCount() >= 2 { positioned = true; break }
            apply("b+", note: "Rotate the B face until 2 or 4 bottom corners are correctly positioned: B+")
        }
        if !positioned { fatalError("could not position bottom corners via B rotation") }

        if bottomCornersPositionedCount() < 4 {
            let misplaced = findMisplacedBottomCorners()
            let adjacent = Solver.adjacentCornerPairs.contains(misplaced)
            let target: Set<String> = adjacent ? ["BFL", "BFR"] : ["BFL", "BPR"]
            let seq = adjacent ? "r- b- r+ f+ b+ f- r- b+ r+ b2" : "r- b- r+ f+ b2 f- r- b+ r+ b+"
            let label = adjacent ? "Exchange BFL and BFR" : "Exchange BFL and BPR"
            let spinName = spinMapping(pair: misplaced, target: target)
            spin(spinName)
            apply(seq, note: "\(label): \(seq.uppercased())")
            unspin(spinName)
        }

        convergeViaRotationSearch(
            sequence: "r- b- r+ b- r- b2 r+ b2",
            isDone: { c in self.bottomCornersOriented(c) },
            maxDepth: 4,
            noteTemplate: "Match the bottom-corner color pattern (turning the whole cube if needed), "
                + "then orient bottom-corner cubes: R- B- R+ B- R- B2 R+ B2"
        )
    }

    private func findMisplacedBottomCorners() -> Set<String> {
        var misplaced: [String] = []
        for (name, cells) in cornerPositions where name.hasPrefix("B") {
            let colors = Set(cells.map { center($0.face) })
            let actual = Set(cells.map { cell($0.face, $0.row, $0.col) })
            if colors != actual { misplaced.append(name) }
        }
        guard misplaced.count == 2 else { fatalError("expected exactly 2 misplaced bottom corners, found \(misplaced)") }
        return Set(misplaced)
    }

    private func spinMapping(pair: Set<String>, target: Set<String>) -> Spin {
        for spinName in allSpins {
            let mapped: Set<String> = spinName == .none ? pair : Set(pair.map { cornerPerm[spinName]![$0]! })
            if mapped == target { return spinName }
        }
        fatalError("no spin maps \(pair) to \(target)")
    }

    // ---------- STEP 5: bottom edges (all 4 at once) ----------

    static let seq5A = "l- r+ f+ l+ r- b2 l- r+ f+ l+ r-"
    static let seq5D = "l- r+ f2 l+ r- b2 l- r+ f+ l+ r- b2 l- r+ f2 l+ r- b-"
    static let seq5E = "l- r+ f+ l+ r- b+ l- r+ f+ l+ r- b+ l- r+ f2 l+ r- b+ "
        + "l- r+ f+ l+ r- b+ l- r+ f+ l+ r- b2"
    static let seq5F = "l- r+ f+ l+ r- b- l- r+ f- l+ r- b- l- r+ f2 l+ r-"

    static let seqLabels: [String: String] = [
        seq5A: "(L- R+) F+ (L+ R-) B2 (L- R+) F+ (L+ R-)",
        seq5D: "(L- R+) F2 (L+ R-) B2 (L- R+) F+ (L+ R-) B2 (L- R+) F2 (L+ R-) B-",
        seq5E: "(L- R+) F+ (L+ R-) B+ (L- R+) F+ (L+ R-) B+ (L- R+) F2 (L+ R-) B+ "
            + "(L- R+) F+ (L+ R-) B+ (L- R+) F+ (L+ R-) B2",
        seq5F: "(L- R+) F+ (L+ R-) B- (L- R+) F- (L+ R-) B- (L- R+) F2 (L+ R-)",
    ]

    private func bottomEdgesPositionedCount() -> Int {
        var count = 0
        for (name, cells) in edgePositions where name.hasPrefix("B") {
            let colors = Set(cells.map { center($0.face) })
            let actual = Set(cells.map { cell($0.face, $0.row, $0.col) })
            if colors == actual { count += 1 }
        }
        return count
    }

    func solveBottomEdges() {
        beginStep("STEP 5: BOTTOM EDGES (BF, BL, BP, BR)")
        let positioned = bottomEdgesPositionedCount()
        if positioned == 0 || positioned == 1 {
            let label = "Do the following sequence (all 11 moves)"
            apply(Solver.seq5A, note: "\(label): \(Solver.seqLabels[Solver.seq5A]!)")
        }

        if cube.isWon() { return }

        convergeViaRotationSearchMulti(
            sequences: [Solver.seq5D, Solver.seq5E, Solver.seq5F, Solver.seq5A],
            isDone: { c in c.isWon() },
            maxDepth: 4,
            noteTemplate: nil
        )
    }

    private func convergeViaRotationSearch(sequence: String, isDone: @escaping (Cube) -> Bool, maxDepth: Int = 4, noteTemplate: String? = nil) {
        convergeViaRotationSearchMulti(sequences: [sequence], isDone: isDone, maxDepth: maxDepth, noteTemplate: noteTemplate)
    }

    /// Book steps like 4D/4E and 5C rely on visually matching the cube to
    /// one of a handful of diagrams to pick a whole-cube rotation (and, in
    /// step 5's case, which of a few fixed sequences) before proceeding;
    /// picking wrong just yields a different (still-legal) intermediate
    /// pattern, never regresses. Rather than transcribe those diagrams, do a
    /// bounded breadth-first search over (rotation, sequence) choices (via
    /// deep-copy simulation) and apply whichever short path of choices
    /// actually reaches the solved condition.
    private func convergeViaRotationSearchMulti(sequences: [String], isDone: @escaping (Cube) -> Bool, maxDepth: Int = 4, noteTemplate: String?) {
        if isDone(cube) { return }
        var frontier: [(Cube, [(Spin, String)])] = [(cube.deepCopy(), [])]
        for _ in 0..<maxDepth {
            var nextFrontier: [(Cube, [(Spin, String)])] = []
            for (state, path) in frontier {
                for seq in sequences {
                    for spinName in allSpins {
                        let trial = state.deepCopy()
                        if spinName != .none { trial.apply(spin: spinName) }
                        for mv in seq.split(separator: " ") { trial.move(String(mv)) }
                        if spinName != .none { trial.apply(spin: undoSpin[spinName]!) }
                        let newPath = path + [(spinName, seq)]
                        if isDone(trial) {
                            for (sp, sq) in newPath {
                                spin(sp)
                                let label = Solver.seqLabels[sq]
                                let text = noteTemplate ?? (label.map { "Do the following sequence: \($0)" } ?? sq.uppercased())
                                apply(sq, note: text)
                                unspin(sp)
                            }
                            return
                        }
                        nextFrontier.append((trial, newPath))
                    }
                }
            }
            frontier = nextFrontier
        }
        fatalError("rotation search failed to converge")
    }

    // ---------- full solve ----------

    @discardableResult
    func solve() -> Bool {
        solveTopEdges()
        solveTopCorners()
        solveVerticalEdges()
        solveBottomCorners()
        solveBottomEdges()
        return cube.isWon()
    }
}
