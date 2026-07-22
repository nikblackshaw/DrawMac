import SwiftUI

struct ContentView: View {
    @State private var selectedGame: GameType = .lotto
    @AppStorage("ballScale") private var ballScale: Double = 1.0
    @AppStorage("fontScale") private var fontScale: Double = 1.0
    @EnvironmentObject var lottoStore: LottoDataStore
    @EnvironmentObject var euroStore: EuroDataStore
    @EnvironmentObject var savedStore: SavedPicksStore
    @EnvironmentObject var trackedStore: TrackedPicksStore

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                List(GameType.allCases, selection: $selectedGame) { game in
                    Label(game.rawValue, systemImage: gameIcon(game))
                        .scaledFont(15, weight: .bold)
                        .padding(.vertical, 4)
                }
                .navigationTitle("JanDraw")

                Divider()

                VStack(spacing: 8) {
                    VStack(spacing: 4) {
                        HStack {
                            Text("Ball Size")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("\(Int(ballScale * 100))%")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .frame(width: 35)
                        }
                        Slider(value: $ballScale, in: 0.5...2.0, step: 0.1)
                            .controlSize(.small)
                    }

                    VStack(spacing: 4) {
                        HStack {
                            Text("Font Size")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("\(Int(fontScale * 100))%")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .frame(width: 35)
                        }
                        Slider(value: $fontScale, in: 0.5...2.0, step: 0.1)
                            .controlSize(.small)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
        } detail: {
            switch selectedGame {
            case .lotto:
                LottoView()
                    .environmentObject(lottoStore)
                    .environmentObject(savedStore)
                    .environmentObject(trackedStore)
            case .euro:
                EuroView()
                    .environmentObject(euroStore)
                    .environmentObject(savedStore)
                    .environmentObject(trackedStore)
            case .saved:
                SavedPicksView(savedStore: savedStore)
            case .learned:
                LearnedExperienceView()
                    .environmentObject(lottoStore)
                    .environmentObject(euroStore)
                    .environmentObject(trackedStore)
                    .environmentObject(savedStore)
            }
        }
        .onAppear {
            lottoStore.loadCSV()
            euroStore.loadCSV()
        }
    }

    private func gameIcon(_ game: GameType) -> String {
        switch game {
        case .lotto: return "l.circle.fill"
        case .euro: return "e.circle.fill"
        case .saved: return "star.fill"
        case .learned: return "brain.head.profile"
        }
    }
}
