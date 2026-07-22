import SwiftUI

enum EuroTab: String, CaseIterable, Identifiable {
    case generator = "Generator"
    case predictions = "Golden Predictions"
    case analysis = "Analysis"
    case history = "History"
    var id: Self { self }
}

struct EuroView: View {
    @State private var selectedTab: EuroTab = .generator
    @EnvironmentObject var store: EuroDataStore
    @EnvironmentObject var savedStore: SavedPicksStore
    @EnvironmentObject var trackedStore: TrackedPicksStore

    var body: some View {
        VStack(spacing: 0) {
            Picker("Tab", selection: $selectedTab) {
                ForEach(EuroTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding()

            switch selectedTab {
            case .generator:
                EuroGeneratorView()
                    .environmentObject(store)
                    .environmentObject(savedStore)
                    .environmentObject(trackedStore)
            case .predictions:
                EuroGoldenPredictionsView()
                    .environmentObject(store)
                    .environmentObject(savedStore)
                    .environmentObject(trackedStore)
            case .analysis:
                EuroFrequencyView()
            case .history:
                EuroHistoryView()
            }
        }
    }
}
