import SwiftUI

/// Book-style solve instructions, one step at a time, anchored to the
/// bottom of the screen so the cube itself stays fully visible above it.
/// "Next Step" plays that instruction's moves (animated) and advances.
struct SolveStepBar: View {
    @ObservedObject var coordinator: CubeSceneCoordinator
    @State private var isAdvancing = false
    @State private var showingAllSteps = false

    private var isDone: Bool {
        coordinator.currentSolveIndex >= coordinator.solveEntries.count
    }
    private var canGoBack: Bool {
        coordinator.currentSolveIndex > 0
    }

    var body: some View {
        VStack(spacing: 8) {
            if let warning = coordinator.manualTurnWarning {
                Text(warning)
                    .font(.caption.bold())
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
            }

            if isDone {
                Text("Solved! 🎉")
                    .font(.headline)
            } else {
                let current = coordinator.solveEntries[coordinator.currentSolveIndex]
                let (description, moves) = splitOffTrailingMoves(current.entry.text)
                Text(current.stepName)
                    .font(.caption2.bold())
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)
                Text(description)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let moves {
                    Text(moves)
                        .font(.system(.subheadline, design: .monospaced).bold())
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                showingAllSteps = true
            } label: {
                Text("Step \(min(coordinator.currentSolveIndex + 1, coordinator.solveEntries.count)) of \(coordinator.solveEntries.count) · See all")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .underline()
            }
            .disabled(coordinator.isAutoPlayingAllSteps)

            HStack(spacing: 12) {
                Button("Exit") { coordinator.endSolving() }
                if coordinator.isAutoPlayingAllSteps {
                    ProgressView()
                    Text("Playing all steps…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Button(isAdvancing ? "…" : "← Back") {
                        isAdvancing = true
                        coordinator.playPreviousSolveStep { isAdvancing = false }
                    }
                    .disabled(isAdvancing || !canGoBack)
                    if !isDone {
                        Button(isAdvancing ? "Playing…" : "Next Step →") {
                            isAdvancing = true
                            coordinator.playCurrentSolveStep { isAdvancing = false }
                        }
                        .disabled(isAdvancing)
                    }
                }
            }
            .buttonStyle(PillButtonStyle())
        }
        .animation(.easeInOut, value: coordinator.manualTurnWarning)
        .padding()
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .sheet(isPresented: $showingAllSteps) {
            AllStepsView(coordinator: coordinator)
        }
    }
}

/// Solver instruction text always ends with "<description>: <MOVES>" (e.g.
/// "Move PT to FT: R- B- R+") — splits off that trailing move sequence so
/// it can be shown on its own bold line instead of buried in a sentence.
/// Falls back to treating the whole string as description if there's no
/// colon to split on. Internal (not private) so tests can verify it.
func splitOffTrailingMoves(_ text: String) -> (description: String, moves: String?) {
    guard let range = text.range(of: ": ", options: .backwards) else {
        return (text, nil)
    }
    return (String(text[..<range.lowerBound]), String(text[range.upperBound...]))
}

/// Read-only overview of every recorded solve instruction, grouped by
/// method step, with a marker for what's already been played, what's next,
/// and what's still ahead — opened from the "See all" link in the step bar.
struct AllStepsView: View {
    @ObservedObject var coordinator: CubeSceneCoordinator
    @Environment(\.dismiss) private var dismiss

    private struct Group {
        let stepName: String
        let items: [(index: Int, text: String)]
    }

    private var groupedSteps: [Group] {
        var result: [Group] = []
        for (i, entry) in coordinator.solveEntries.enumerated() {
            if !result.isEmpty && result[result.count - 1].stepName == entry.stepName {
                result[result.count - 1] = Group(
                    stepName: entry.stepName,
                    items: result[result.count - 1].items + [(index: i, text: entry.entry.text)]
                )
            } else {
                result.append(Group(stepName: entry.stepName, items: [(index: i, text: entry.entry.text)]))
            }
        }
        return result
    }

    private var isFullyDone: Bool {
        coordinator.currentSolveIndex >= coordinator.solveEntries.count
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                List {
                    ForEach(Array(groupedSteps.enumerated()), id: \.offset) { _, group in
                        Section(group.stepName) {
                            ForEach(group.items, id: \.index) { item in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: iconName(for: item.index))
                                        .foregroundStyle(iconColor(for: item.index))
                                    Text(item.text)
                                        .font(.subheadline)
                                }
                            }
                        }
                    }
                }

                if !isFullyDone {
                    Button {
                        dismiss()
                        coordinator.playAllRemainingSteps()
                    } label: {
                        Label("Play All Remaining Steps", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding()
                }
            }
            .navigationTitle("All Steps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func iconName(for index: Int) -> String {
        if index < coordinator.currentSolveIndex { return "checkmark.circle.fill" }
        if index == coordinator.currentSolveIndex { return "arrow.right.circle.fill" }
        return "circle"
    }

    private func iconColor(for index: Int) -> Color {
        if index < coordinator.currentSolveIndex { return .green }
        if index == coordinator.currentSolveIndex { return .accentColor }
        return .secondary
    }
}
