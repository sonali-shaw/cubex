import SwiftUI

struct ContentView: View {
    @StateObject private var coordinator = CubeSceneCoordinator()
    @State private var showingTutorial = false

    var body: some View {
        ZStack {
            CubeSceneView(coordinator: coordinator)
                .ignoresSafeArea()

            VStack {
                ZStack {
                    viewingFaceLabel
                    HStack {
                        helpButton
                        Spacer()
                        statusPill
                    }
                }
                Spacer()
                // The solve step bar replaces the normal control bar at the
                // bottom while solving, rather than covering the cube with
                // a sheet — the whole point is to keep the cube in view.
                if coordinator.isSolving {
                    SolveStepBar(coordinator: coordinator)
                } else {
                    controlBar
                }
            }
            .padding()
        }
        .sheet(isPresented: $showingTutorial) {
            CubeTutorialView()
        }
    }

    private var helpButton: some View {
        Button {
            showingTutorial = true
        } label: {
            Image(systemName: "questionmark.circle.fill")
                .font(.title2)
                .foregroundStyle(.primary)
                .padding(8)
                .background(.ultraThinMaterial, in: Circle())
        }
    }

    private var viewingFaceLabel: some View {
        Text("Viewing: \(coordinator.viewingFaceName)")
            .font(.caption)
            .textCase(.uppercase)
            .tracking(1)
            .foregroundStyle(.secondary)
            .opacity(0.75)
    }

    private var statusPill: some View {
        Text(coordinator.isWon ? "Solved! 🎉" : "Unsolved")
            .font(.caption.bold())
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
    }

    private var controlBar: some View {
        HStack(spacing: 12) {
            Button("Scramble") { coordinator.scramble(numMoves: 25) }
            Button("Reset") { coordinator.reset() }
            Button("Solve") { coordinator.beginSolving() }
        }
        .buttonStyle(PillButtonStyle())
        .disabled(coordinator.busy)
        .padding(.bottom, 8)
    }
}

struct PillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.bold())
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: Capsule())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

#Preview {
    ContentView()
}
