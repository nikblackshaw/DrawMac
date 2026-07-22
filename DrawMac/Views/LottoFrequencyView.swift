import SwiftUI

struct LottoFrequencyView: View {
    @EnvironmentObject var store: LottoDataStore

    var body: some View {
        Group {
            if let stats = store.stats {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Number Frequency Analysis")
                            .font(.title2.bold())
                            .padding(.horizontal)

                        HStack(alignment: .top, spacing: 30) {
                            FrequencyColumn(title: "Most Frequent", numbers: stats.mostFrequentNumbers, color: .lottoRed)
                            FrequencyColumn(title: "Least Frequent", numbers: stats.leastFrequentNumbers, color: .blue)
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

struct FrequencyColumn: View {
    let title: String
    let numbers: [(number: Int, count: Int)]
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundColor(color)
            Divider()
            ForEach(numbers, id: \.number) { item in
                HStack {
                    BallView(number: item.number, size: 28, color: color)
                    Spacer()
                    Text("\(item.count)x")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .frame(maxWidth: 200)
    }
}
