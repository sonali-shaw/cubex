import XCTest
import SceneKit
@testable import CubeApp

/// SCNBox's per-material face order isn't obvious from the docs alone, so
/// this verifies it directly from the geometry data (no rendering/hit-
/// testing needed) rather than trusting memory of the docs -- same "verify
/// empirically" approach used throughout this project for exactly this kind
/// of easy-to-get-backwards mapping.
///
/// Empirically (see the diagnostic run this test replaced): SCNBox's normal
/// source has 24 vertices — 6 faces x 4 vertices each — laid out as 6
/// CONTIGUOUS blocks in material-index order, all sharing a single combined
/// geometryElement (not one element per material, as the class's
/// per-element-is-a-material assumption from THREE.js's BoxGeometry would
/// suggest). So material index i's face normal is just the average normal
/// of vertex block [i*4, i*4+4).
final class SCNBoxMaterialOrderTests: XCTestCase {
    func testMaterialIndexToFaceNormalMapping() {
        let box = SCNBox(width: 1, height: 1, length: 1, chamferRadius: 0)
        guard let normalSource = box.sources(for: .normal).first else {
            XCTFail("expected a normal source")
            return
        }
        let normals = extractVector3s(from: normalSource)
        XCTAssertEqual(normals.count, 24, "expected 6 faces x 4 vertices")

        let vertsPerFace = normals.count / 6
        var faceNormalForIndex: [SCNVector3] = []
        for materialIndex in 0..<6 {
            let block = normals[(materialIndex * vertsPerFace)..<(materialIndex * vertsPerFace + vertsPerFace)]
            var sum = SCNVector3Zero
            for n in block { sum = SCNVector3(sum.x + n.x, sum.y + n.y, sum.z + n.z) }
            faceNormalForIndex.append(SCNVector3(sum.x / Float(vertsPerFace), sum.y / Float(vertsPerFace), sum.z / Float(vertsPerFace)))
        }

        for (i, n) in faceNormalForIndex.enumerated() {
            print("materialIndex \(i) -> averaged normal \(n)")
        }

        // Assert against the observed order so a future SceneKit change (or
        // a mistaken assumption elsewhere in the app) fails loudly instead
        // of silently misplacing sticker colors.
        let expected: [SCNVector3] = [
            SCNVector3(0, 0, 1),   // 0: front (+z)
            SCNVector3(1, 0, 0),   // 1: right (+x)
            SCNVector3(0, 0, -1),  // 2: back/post (-z)
            SCNVector3(-1, 0, 0),  // 3: left (-x)
            SCNVector3(0, 1, 0),   // 4: top (+y)
            SCNVector3(0, -1, 0),  // 5: bottom (-y)
        ]
        for i in 0..<6 {
            let n = faceNormalForIndex[i]
            XCTAssertEqual(n.x, expected[i].x, accuracy: 0.01, "material index \(i), x")
            XCTAssertEqual(n.y, expected[i].y, accuracy: 0.01, "material index \(i), y")
            XCTAssertEqual(n.z, expected[i].z, accuracy: 0.01, "material index \(i), z")
        }
    }
}

// MARK: - geometry data extraction helpers (test-only)

private func extractVector3s(from source: SCNGeometrySource) -> [SCNVector3] {
    var result: [SCNVector3] = []
    source.data.withUnsafeBytes { (rawBuffer: UnsafeRawBufferPointer) in
        for i in 0..<source.vectorCount {
            let offset = source.dataOffset + i * source.dataStride
            let x = rawBuffer.load(fromByteOffset: offset, as: Float.self)
            let y = rawBuffer.load(fromByteOffset: offset + source.bytesPerComponent, as: Float.self)
            let z = rawBuffer.load(fromByteOffset: offset + source.bytesPerComponent * 2, as: Float.self)
            result.append(SCNVector3(x, y, z))
        }
    }
    return result
}
