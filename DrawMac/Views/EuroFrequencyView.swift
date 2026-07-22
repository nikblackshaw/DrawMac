import SwiftUI

struct EuroFrequencyView: View {
    @EnvironmentObject var store: EuroDataStore

    var body: some View {
        Group {
            if let stats = store.stats {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Number & Star Frequency Analysis")
                            .font(.title2.bold())
                            .padding(.horizontal)

                        HStack(alignment: .top, spacing: 30) {
                            FrequencyColumn(title: "Most Frequent Numbers", numbers: stats.mostFrequentNumbers, color: .euroBlue)
                            FrequencyColumn(title: "Least Frequent Numbers", numbers: stats.leastFrequentNumbers, color: .blue)
                        }
                        .padding(.horizontal)

                        HStack(alignment: .top, spacing: 30) {
                            FrequencyColumn(title: "Most Frequent Stars", numbers: stats.mostFrequentStars, color: .yellow)
                        }
                        .padding(.horizontal)
                    }
                    .padding(.vertical)
                }
            } else if store.isLoading {
                ProgressView("Analyzing...")
            } else {
                ContentUnavailableView("No Data", systemImage: "chart.bar", description: Text("Load draw history first."))
            }
        }
    }
}
