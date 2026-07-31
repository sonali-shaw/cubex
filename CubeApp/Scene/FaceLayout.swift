import SceneKit

/// Which world axis + which end of it each named face lives on. Matches the
/// web app's FACE_AXIS mapping exactly (an arbitrary but fixed convention).
struct AxisSign {
    let axis: Character // "x", "y", or "z"
    let sign: Int        // +1 or -1
}

let faceAxis: [String: AxisSign] = [
    "front": AxisSign(axis: "z", sign: 1),
    "post": AxisSign(axis: "z", sign: -1),
    "top": AxisSign(axis: "y", sign: 1),
    "bottom": AxisSign(axis: "y", sign: -1),
    "right": AxisSign(axis: "x", sign: 1),
    "left": AxisSign(axis: "x", sign: -1),
]

let faceNames = Array(faceAxis.keys)

/// SCNBox's per-material face order, empirically verified in
/// SCNBoxMaterialOrderTests (not documented clearly enough to just assume):
/// index 0=front(+z), 1=right(+x), 2=post/back(-z), 3=left(-x), 4=top(+y),
/// 5=bottom(-y).
let materialIndexForFace: [String: Int] = [
    "front": 0, "right": 1, "post": 2, "left": 3, "top": 4, "bottom": 5,
]
let faceForMaterialIndex: [Int: String] = Dictionary(uniqueKeysWithValues: materialIndexForFace.map { ($1, $0) })

/// For each face, the (right, up) directions used to lay its 3x3 grid onto
/// cubie positions — row 0 = top, col 0 = left, viewed from directly outside
/// that face looking straight at it. Ported from the web app's
/// FACE_AXES_2D, derived the same way there: right = forward x up (forward
/// being the direction the viewer looks, i.e. the negative of that face's
/// outward normal).
struct Axes2D {
    let right: SCNVector3
    let up: SCNVector3
}

let faceAxes2D: [String: Axes2D] = [
    "front": Axes2D(right: SCNVector3(1, 0, 0), up: SCNVector3(0, 1, 0)),
    "post": Axes2D(right: SCNVector3(-1, 0, 0), up: SCNVector3(0, 1, 0)),
    "top": Axes2D(right: SCNVector3(1, 0, 0), up: SCNVector3(0, 0, -1)),
    "bottom": Axes2D(right: SCNVector3(1, 0, 0), up: SCNVector3(0, 0, 1)),
    "right": Axes2D(right: SCNVector3(0, 0, -1), up: SCNVector3(0, 1, 0)),
    "left": Axes2D(right: SCNVector3(0, 0, 1), up: SCNVector3(0, 1, 0)),
]

func axisSignForFace(_ face: String) -> AxisSign { faceAxis[face]! }

func axisVector(_ axis: Character) -> SCNVector3 {
    switch axis {
    case "x": return SCNVector3(1, 0, 0)
    case "y": return SCNVector3(0, 1, 0)
    case "z": return SCNVector3(0, 0, 1)
    default: fatalError("unknown axis \(axis)")
    }
}

/// cube.py's move-code letter for the face turn identified by which world
/// axis is spinning and which layer (grid coordinate along that axis).
/// Ported from the web app's faceCodeForLayer.
func moveFaceCode(axis: Character, coord: Int) -> Character {
    switch (axis, coord) {
    case ("x", 1): return "r"
    case ("x", -1): return "l"
    case ("y", 1): return "t"
    case ("y", -1): return "b"
    case ("z", 1): return "f"
    case ("z", -1): return "p"
    default: fatalError("no face for axis \(axis) coord \(coord)")
    }
}

func dot(_ a: SCNVector3, _ b: SCNVector3) -> Float {
    a.x * b.x + a.y * b.y + a.z * b.z
}

func cross(_ a: SCNVector3, _ b: SCNVector3) -> SCNVector3 {
    SCNVector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}
