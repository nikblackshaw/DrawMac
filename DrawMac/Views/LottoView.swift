import SwiftUI

struct LottoView: View {
    @State private var selectedTab: LottoAnalysisTab = .history
    @EnvironmentObject var store: LottoDataStore
    @EnvironmentObject var savedStore: SavedPicksStore
    @EnvironmentObject var trackedStore: TrackedPicksStore

    var body: some View {
        VStack(spacing: 0) {
            Picker("Tab", selection: $selectedTab) {
                ForEach(LottoAnalysisTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding()

            switch selectedTab {
            case .history:
                LottoHistoryView()
            case .analysis:
                LottoFrequencyView()
            case .generator:
                LottoGeneratorView()
                    .environmentObject(store)
                    .environmentObject(savedStore)
                    .environmentObject(trackedStore)
            case .predictions:
                GoldenPredictionsView()
                    .environmentObject(store)
                    .environmentObject(savedStore)
                    .environmentObject(trackedStore)
            }
        }
    }
}
