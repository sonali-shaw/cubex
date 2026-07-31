import SwiftUI

/// A quick-reference sheet explaining the cube's face names/colors and the
/// move notation used in solve instructions (e.g. "F- T+ L- T-"), opened
/// from the help button. The unfolded net diagram draws its swatches
/// straight from colorForLetter, so it can never drift out of sync with
/// the actual cube colors.
struct CubeTutorialView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(spacing: 10) {
                        CubeNetDiagram()
                        Text("Solve instructions refer to each face by its letter — this is the cube unfolded flat, so you can see all six at once.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Move Notation")
                            .font(.headline)
                        notationRow(symbol: "F+", explanation: "Turn that face clockwise a quarter turn, looking straight at it.")
                        notationRow(symbol: "F-", explanation: "Turn that face counterclockwise a quarter turn.")
                        notationRow(symbol: "F2", explanation: "Turn that face a half turn (180°) — direction doesn't matter.")
                        Text("Swap F for any other face letter — R, L, P, T, B — to turn that face instead.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Piece Position Codes")
                            .font(.headline)
                        Text("Solve steps name pieces by the faces they touch: two letters for an edge piece, three for a corner. For example, FRT is the corner where the Front, Right, and Top faces meet.")
                            .font(.subheadline)

                        Text("EDGES")
                            .font(.caption2.bold())
                            .foregroundStyle(.secondary)
                        codeGrid(["FT", "LT", "PT", "RT", "FL", "FR", "LP", "PR", "BF", "BL", "BP", "BR"])

                        Text("CORNERS")
                            .font(.caption2.bold())
                            .foregroundStyle(.secondary)
                        codeGrid(["FLT", "FRT", "LPT", "PRT", "BFL", "BFR", "BLP", "BPR"])
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Playing With the Cube")
                            .font(.headline)
                        bulletRow("Drag a sticker to turn that face.")
                        bulletRow("Drag empty space to orbit your view around the cube.")
                        bulletRow("Pinch to zoom in or out.")
                        bulletRow("Tap Solve for step-by-step instructions — use Next/Back to go one move at a time, or See All to preview or play the whole solution at once.")
                    }
                }
                .padding()
            }
            .navigationTitle("How to Read the Cube")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func notationRow(symbol: String, explanation: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(symbol)
                .font(.system(.body, design: .monospaced).bold())
                .frame(width: 34, alignment: .leading)
            Text(explanation)
                .font(.subheadline)
        }
    }

    private func bulletRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
            Text(text)
                .font(.subheadline)
        }
    }

    private func codeGrid(_ codes: [String]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(codes, id: \.self) { code in
                Text(code)
                    .font(.system(.footnote, design: .monospaced).bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }
}

/// The cube's six faces laid out flat (an unfolded "net"), each labeled
/// with its letter and name, colored using the app's real sticker colors.
private struct CubeNetDiagram: View {
    private let cell: CGFloat = 54

    var body: some View {
        let columns = Array(repeating: GridItem(.fixed(cell), spacing: 4), count: 4)
        LazyVGrid(columns: columns, spacing: 4) {
            blank; faceCell("o", "Top"); blank; blank
            faceCell("g", "Left"); faceCell("w", "Front"); faceCell("b", "Right"); faceCell("y", "Post (Back)")
            blank; faceCell("r", "Bottom"); blank; blank
        }
    }

    private var blank: some View {
        Color.clear.frame(width: cell, height: cell)
    }

    private func faceCell(_ letter: Character, _ name: String) -> some View {
        let swatch = colorForLetter[letter] ?? .magenta
        return VStack(spacing: 2) {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(swatch))
                .frame(width: cell, height: cell)
                .overlay(
                    Text(String(letter).uppercased())
                        .font(.caption.bold())
                        .foregroundStyle(swatch.isLight ? .black : .white)
                )
            Text(name)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

private extension UIColor {
    var isLight: Bool {
        var white: CGFloat = 0
        var alpha: CGFloat = 0
        if getWhite(&white, alpha: &alpha) { return white > 0.6 }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return (0.299 * r + 0.587 * g + 0.114 * b) > 0.6
    }
}
