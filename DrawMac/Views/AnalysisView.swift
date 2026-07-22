import SwiftUI

enum AnalysisTab: String, CaseIterable, Identifiable {
    case overall = "Overall"
    case frequency = "Frequency"
    case strategy = "Strategy"
    case numbers = "Numbers"
    var id: Self { self }
}

struct AnalysisView: View {
    @EnvironmentObject var trackedStore: TrackedPicksStore
    @State private var selectedTab: AnalysisTab = .overall

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Analysis")
                .font(.title2)
                .fontWeight(.bold)

            Picker("Tab", selection: $selectedTab) {
                ForEach(AnalysisTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)

            ScrollView {
                switch selectedTab {
                case .overall:
                    overallView
                case .frequency:
                    frequencyView
                case .strategy:
                    strategyView
                case .numbers:
                    numbersView
                }
            }
        }
    }

    private var overallView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Overall Performance")
                .font(.headline)

            HStack(spacing: 20) {
                StatBox(title: "Total Picks", value: "\(trackedStore.totalTracked)")
                StatBox(title: "Matched", value: "\(trackedStore.totalMatched)")
                StatBox(title: "Best Match", value: "\(trackedStore.bestMatch)")
                StatBox(title: "Win Rate", value: winRateText)
            }

            Divider()

            Text("Recent Picks")
                .font(.headline)

            ForEach(trackedStore.picks.suffix(10).reversed()) { pick in
                PickRow(pick: pick)
            }
        }
    }

    private var winRateText: String {
        guard trackedStore.totalTracked > 0 else { return "0%" }
        let rate = Double(trackedStore.totalMatched) / Double(trackedStore.totalTracked) * 100
        return String(format: "%.1f%%", rate)
    }

    private var frequencyView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Number Frequency in Picks")
                .font(.headline)

            let data = trackedStore.learningData
            let sorted = data.numberPerformance.sorted { $0.value > $1.value }

            if sorted.isEmpty {
                ContentUnavailableView(
                    "No Data",
                    systemImage: "chart.bar",
                    description: Text("Wait for draw comparisons to see frequency data.")
                )
            } else {
                ForEach(sorted.prefix(20), id: \.key) { num, count in
                    HStack {
                        Text("Number \(num)")
                            .frame(width: 100, alignment: .leading)
                        ProgressView(value: Double(count), total: Double(sorted.first?.value ?? 1))
                            .frame(maxWidth: 200)
                        Text("\(count)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
    }

    private var strategyView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Strategy Performance")
                .font(.headline)

            let data = trackedStore.learningData
            let sorted = data.strategyPerformance.sorted { $0.value > $1.value }

            if sorted.isEmpty {
                ContentUnavailableView(
                    "No Data",
                    systemImage: "chart.bar",
                    description: Text("Wait for draw comparisons to see strategy data.")
                )
            } else {
                ForEach(sorted, id: \.key) { strategy, score in
                    HStack {
                        Text(strategy)
                            .frame(width: 120, alignment: .leading)
                        ProgressView(value: Double(score), total: Double(sorted.first?.value ?? 1))
                            .frame(maxWidth: 200)
                        Text("\(score)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
    }

    private var numbersView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Range Performance")
                .font(.headline)

            let data = trackedStore.learningData

            HStack(spacing: 20) {
                RangeStatBox(title: "Low Heavy", count: data.rangePerformance["low_heavy"] ?? 0)
                RangeStatBox(title: "High Heavy", count: data.rangePerformance["high_heavy"] ?? 0)
                RangeStatBox(title: "Balanced", count: data.rangePerformance["balanced"] ?? 0)
            }

            Divider()

            Text("Top Performing Numbers")
                .font(.headline)

            let sorted = data.numberPerformance.sorted { $0.value > $1.value }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 8) {
                ForEach(sorted.prefix(30), id: \.key) { num, count in
                    VStack {
                        BallView(number: num, size: 36, color: .blue)
                        Text("\(count)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
    }
}

struct PickRow: View {
    let pick: TrackedPick

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(pick.game)
                    .font(.caption)
                    .foregroundColor(.secondary)
                HStack(spacing: 2) {
                    ForEach(pick.numbers.prefix(6), id: \.self) { num in
                        BallView(number: num, size: 24, color: pick.game == "Lotto" ? .red : .blue)
                    }
                    if !pick.stars.isEmpty {
                        Text("+")
                            .font(.caption2)
                        ForEach(pick.stars, id: \.self) { star in
                            BallView(number: star, size: 20, color: .yellow)
                        }
                    }
                }
            }
            Spacer()
            if let matchCount = pick.matchCount {
                Text("\(matchCount) matches")
                    .font(.caption)
                    .foregroundColor(matchCount >= 3 ? .green : .secondary)
            } else {
                Text("Pending")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
        .padding(.vertical, 2)
    }
}

struct RangeStatBox: View {
    let title: String
    let count: Int

    var body: some View {
        VStack {
            Text("\(count)")
                .font(.title3)
                .fontWeight(.bold)
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(minWidth: 80)
        .padding()
        .background(.ultraThinMaterial)
        .cornerRadius(8)
    }
}
