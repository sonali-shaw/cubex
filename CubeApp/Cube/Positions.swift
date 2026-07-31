import Foundation

/// Empirically-derived (see the Python project's diagnose.py) map of the
/// book's named edge/corner positions to (face, row, col) cells — ported
/// directly from positions.py, values unchanged.
struct CellRef {
    let face: String
    let row: Int
    let col: Int
}

let edgePositions: [String: [CellRef]] = [
    "FT": [CellRef(face: "front", row: 0, col: 1), CellRef(face: "top", row: 2, col: 1)],
    "LT": [CellRef(face: "left", row: 0, col: 1), CellRef(face: "top", row: 1, col: 0)],
    "RT": [CellRef(face: "right", row: 0, col: 1), CellRef(face: "top", row: 1, col: 2)],
    "PT": [CellRef(face: "post", row: 0, col: 1), CellRef(face: "top", row: 0, col: 1)],
    "FL": [CellRef(face: "front", row: 1, col: 0), CellRef(face: "left", row: 1, col: 2)],
    "FR": [CellRef(face: "front", row: 1, col: 2), CellRef(face: "right", row: 1, col: 0)],
    "LP": [CellRef(face: "left", row: 1, col: 0), CellRef(face: "post", row: 1, col: 2)],
    "PR": [CellRef(face: "post", row: 1, col: 0), CellRef(face: "right", row: 1, col: 2)],
    "BF": [CellRef(face: "bottom", row: 0, col: 1), CellRef(face: "front", row: 2, col: 1)],
    "BL": [CellRef(face: "bottom", row: 1, col: 0), CellRef(face: "left", row: 2, col: 1)],
    "BR": [CellRef(face: "bottom", row: 1, col: 2), CellRef(face: "right", row: 2, col: 1)],
    "BP": [CellRef(face: "bottom", row: 2, col: 1), CellRef(face: "post", row: 2, col: 1)],
]

let cornerPositions: [String: [CellRef]] = [
    "FRT": [CellRef(face: "front", row: 0, col: 2), CellRef(face: "right", row: 0, col: 0), CellRef(face: "top", row: 2, col: 2)],
    "FLT": [CellRef(face: "front", row: 0, col: 0), CellRef(face: "left", row: 0, col: 2), CellRef(face: "top", row: 2, col: 0)],
    "PRT": [CellRef(face: "post", row: 0, col: 0), CellRef(face: "right", row: 0, col: 2), CellRef(face: "top", row: 0, col: 2)],
    "LPT": [CellRef(face: "left", row: 0, col: 0), CellRef(face: "post", row: 0, col: 2), CellRef(face: "top", row: 0, col: 0)],
    "BFL": [CellRef(face: "bottom", row: 0, col: 0), CellRef(face: "front", row: 2, col: 0), CellRef(face: "left", row: 2, col: 2)],
    "BFR": [CellRef(face: "bottom", row: 0, col: 2), CellRef(face: "front", row: 2, col: 2), CellRef(face: "right", row: 2, col: 0)],
    "BLP": [CellRef(face: "bottom", row: 2, col: 0), CellRef(face: "left", row: 2, col: 0), CellRef(face: "post", row: 2, col: 2)],
    "BPR": [CellRef(face: "bottom", row: 2, col: 2), CellRef(face: "post", row: 2, col: 0), CellRef(face: "right", row: 2, col: 2)],
]
