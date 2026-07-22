import SwiftUI

enum EuroAnalysisTab: String, CaseIterable, Identifiable {
    case generator = "Generator"
    case predictions = "Golden Predictions"
    case analysis = "Analysis"
    case history = "History"
    var id: Self { self }
}

struct EuroGoldenPredictionsView: View {
    @EnvironmentObject var store: EuroDataStore
    @EnvironmentObject var savedStore: SavedPicksStore
    @EnvironmentObject var trackedStore: TrackedPicksStore
    @State private var showPatterns = false
    @State private var targetScore: String = ""
    @State private var targetQuantity: String = ""
    @State private var targetResults: [EuroGoldenLine] = []
    @State private var isTargetGenerating = false
    @State private var targetTask: Task<Void, Never>?
    @State private var totalGenerated = 0

    var body: some View {
        Group {
            if store.isLoading {
                ProgressView("Analysing patterns...")
            } else if store.draws.isEmpty {
                ContentUnavailableView("No Data", systemImage: "chart.bar", description: Text("Load draw history first."))
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        // Header
                        HStack {
                            Text("Golden Predictions")
                                .font(.title2.bold())
                            Spacer()
                            Button(action: { 
                                let lines = store.generateEuroGoldenPredictions()
                                trackedStore.saveTopEuroGoldenPicks(lines, game: "EuroMillions", generatorType: "euro_golden")
                            }) {
                                Label("Generate", systemImage: "wand.and.stars")
                            }
                            .buttonStyle(.borderedProminent)
                            Button(action: { withAnimation { showPatterns.toggle() } }) {
                                Label(showPatterns ? "Hide Patterns" : "Show Patterns", systemImage: showPatterns ? "eye.slash" : "chart.point.scatter")
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.horizontal)

                        // Help section
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "info.circle")
                                    .foregroundColor(.euroBlue)
                                Text("What the numbers mean?")
                                    .font(.headline)
                            }
                            .padding(.horizontal)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    BallView(number: 1, size: 20, color: .euroBlue)
                                    Text("• Numbers with higher scores are more likely (Bayesian frequency, Fibonacci, Golden ratio)")
                                        .foregroundColor(.secondary)
                                }
                                HStack {
                                    BallView(number: 1, size: 20, color: .purple)
                                    Text("• Fibonacci numbers (marked with 'Fib')")
                                        .foregroundColor(.secondary)
                                }
                                HStack {
                                    BallView(number: 13, size: 20, color: .euroBlue)
                                    BallView(number: 21, size: 20, color: .euroBlue)
                                    Text("• Golden pairs (marked with 'Golden') - separated by golden ratio (≈1.618)")
                                        .foregroundColor(.secondary)
                                }
                                HStack {
                                    BallView(number: 1, size: 20, color: .orange)
                                    Text("• Odd numbers (marked with 'Odd') - Fibonacci and golden pairs help with balance")
                                        .foregroundColor(.secondary)
                                }
                                HStack {
                                    BallView(number: 10, size: 20, color: .blue)
                                    Text("• Low numbers (marked with 'Low') - Balanced low/high (usually 3 low, 2 high)")
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.horizontal)
                        }
                        .padding(.vertical, 8)

                        // Target generation section
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Target Generation")
                                .font(.headline)
                                .padding(.horizontal)

                            HStack(spacing: 12) {
                                TextField("Min Score", text: $targetScore)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 100)
                                    .font(.subheadline)
                                TextField("Qty", text: $targetQuantity)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 70)
                                    .font(.subheadline)

                                if isTargetGenerating {
                                    Button(role: .destructive) {
                                        targetTask?.cancel()
                                        isTargetGenerating = false
                                    } label: {
                                        Label("Cancel", systemImage: "stop.fill")
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(.red)
                                } else {
                                    Button {
                                        guard let minScore = Double(targetScore),
                                              let qty = Int(targetQuantity),
                                              minScore > 0, qty > 0 else { return }
                                        targetResults = []
                                        isTargetGenerating = true
                                        totalGenerated = 0
                                        targetTask = Task {
                                            var found: [EuroGoldenLine] = []
                                            var attempts = 0
                                            while found.count < qty && attempts < 200000 && !Task.isCancelled {
                                                attempts += 1
                                                let batch = store.generateEuroGoldenLinesBatch(count: 20)
                                                await MainActor.run { totalGenerated += batch.count }
                                                for line in batch where line.score >= minScore {
                                                    if !found.contains(where: { $0.numbers == line.numbers && $0.stars == line.stars }) {
                                                        found.append(line)
                                                        await MainActor.run { targetResults = found }
                                                        if found.count >= qty { break }
                                                    }
                                                }
                                                await Task.yield()
                                            }
                                            await MainActor.run { isTargetGenerating = false }
                                        }
                                    } label: {
                                        Label("Generate", systemImage: "wand.and.stars")
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(.euroBlue)
                                }
                            }
                            .padding(.horizontal)

                            if isTargetGenerating || totalGenerated > 0 {
                                HStack(spacing: 8) {
                                    if isTargetGenerating {
                                        ProgressView()
                                            .controlSize(.small)
                                    }
                                    Text("Generated \(totalGenerated) lines — \(targetResults.count)/\(targetQuantity) matching")
                                        .font(.headline)
                                        .foregroundColor(.secondary)
                                }
                                .padding(.horizontal)
                            }

                            if !targetResults.isEmpty {
                                ForEach(Array(targetResults.sorted { $0.score > $1.score }.enumerated()), id: \.element.id) { index, line in
                                    EuroGoldenLineCard(line: line, index: index + 1, numberScores: store.numberScores, savedStore: savedStore, trackedStore: trackedStore)
                                }
                                .padding(.horizontal)
                            }
                        }
                        .padding(.vertical, 8)

                        // Summary stats
                        if !store.numberScores.isEmpty {
                            HStack(spacing: 20) {
                                EuroStatCard(title: "Draws Analysed", value: "\(store.draws.count)", icon: "calendar")
                                EuroStatCard(title: "Golden Patterns", value: "\(store.goldenPatterns.count)", icon: "sparkle")
                                EuroStatCard(title: "Predictions", value: "\(store.goldenPredictions.count)", icon: "number")
                            }
                            .padding(.horizontal)
                        }

                        // Predictions
                        if !store.goldenPredictions.isEmpty {
                            Text("Optimised Lines")
                                .font(.headline)
                                .padding(.horizontal)

                            ForEach(Array(store.goldenPredictions.enumerated()), id: \.element.id) { index, line in
                                EuroGoldenLineCard(line: line, index: index + 1, numberScores: store.numberScores, savedStore: savedStore, trackedStore: trackedStore)
                            }
                            .padding(.horizontal)
                        } else {
                            ContentUnavailableView("Tap Generate", systemImage: "sparkles",
                                description: Text("Generate golden predictions based on Bayesian analysis, Fibonacci numbers, and golden ratio patterns."))
                        }

                        // Patterns section
                        if showPatterns {
                            Divider().padding(.horizontal)
                            Text("Golden Patterns Found (\(store.goldenPatterns.count))")
                                .font(.headline)
                                .padding(.horizontal)

                            if store.goldenPatterns.isEmpty {
                                Text("No patterns detected yet. Try generating predictions first.")
                                    .foregroundColor(.secondary)
                                    .padding(.horizontal)
                            } else {
                                ForEach(Array(store.goldenPatterns.prefix(20))) { pattern in
                                    EuroPatternCard(pattern: pattern)
                                }
                                .padding(.horizontal)
                            }
                        }
                    }
                    .padding(.vertical)
                }
            }
        }
    }
}

struct EuroStatCard: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.euroBlue)
            Text(value)
                .font(.title3.bold())
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color.euroBlue.opacity(0.1))
        .cornerRadius(12)
    }
}

struct EuroGoldenLineCard: View {
    let line: EuroGoldenLine
    let index: Int
    let numberScores: [Int: Double]
    @ObservedObject var savedStore: SavedPicksStore
    @ObservedObject var trackedStore: TrackedPicksStore

    private var sortedNumbers: [(num: Int, score: Double)] {
        line.numbers.map { ($0, numberScores[$0] ?? 0) }
            .sorted { $0.score > $1.score }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Line \(index)")
                    .font(.headline)
                Spacer()
                Button {
                    if savedStore.contains(line.numbers, stars: line.stars, game: "EuroMillions") {
                        if let existing = savedStore.picks.first(where: { $0.game == "EuroMillions" && $0.numbers == line.numbers && $0.stars == line.stars }) {
                            savedStore.remove(existing)
                        }
                    } else {
                        let pick = SavedPick(game: "EuroMillions", numbers: line.numbers, stars: line.stars, score: Int(line.score), strategy: "Golden")
                        savedStore.save(pick)
                        let tracked = TrackedPick(game: "EuroMillions", generatorType: "manual", numbers: line.numbers, stars: line.stars, score: Int(line.score))
                        trackedStore.picks.append(tracked)
                        trackedStore.persistPicks()
                    }
                } label: {
                    Image(systemName: savedStore.contains(line.numbers, stars: line.stars, game: "EuroMillions") ? "star.fill" : "star")
                        .foregroundColor(.yellow)
                }
                .buttonStyle(.borderless)
                Button {
                    let pick = TrackedPick(game: "EuroMillions", generatorType: "euro_golden", numbers: line.numbers, stars: line.stars, score: Int(line.score))
                    trackedStore.picks.append(pick)
                    trackedStore.persistPicks()
                } label: {
                    Image(systemName: isTracked ? "brain.fill" : "brain")
                        .foregroundColor(.purple)
                }
                .buttonStyle(.borderless)
                Text("Score: \(String(format: "%.0f", line.score))")
                    .font(.title3)
                    .foregroundColor(.secondary)
            }

            HStack(alignment: .top, spacing: 8) {
                ForEach(Array(sortedNumbers.enumerated()), id: \.element.num) { idx, item in
                    VStack(spacing: 2) {
                        Text("#\(idx + 1)")
                            .font(.system(size: 8))
                            .foregroundColor(.secondary)
                        BallView(number: item.num, size: 32, color: ballColor(for: item.num))
                        Text(String(format: "%.1f", item.score))
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                }
            }

            if !line.stars.isEmpty {
                HStack(spacing: 4) {
                    Text("Stars:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    ForEach(line.stars, id: \.self) { star in
                        EuroStarView(number: star, size: 28)
                    }
                }
            }

            HStack {
                Label("\(line.fibonacciCount) Fib", systemImage: "number")
                Label("\(line.goldenPairs.count) Golden", systemImage: "sparkle")
                Label("Odd: \(line.oddCount)", systemImage: "circle.lefthalf.filled")
                Label("Low: \(line.lowCount)", systemImage: "arrow.down")
            }
            .font(.caption)
            .foregroundColor(.secondary)

            if !line.goldenPairs.isEmpty {
                Text("Golden pairs: " + line.goldenPairs.map { "\($0):\($1) (\(String(format: "%.3f", $2)))" }.joined(separator: ", "))
                    .font(.caption)
                    .foregroundColor(.euroBlue)
            }
        }
        .padding()
        .background(Color.euroBlue.opacity(0.05))
        .cornerRadius(12)
    }

    private var isTracked: Bool {
        trackedStore.picks.contains { $0.numbers == line.numbers && $0.stars == line.stars && $0.game == "EuroMillions" }
    }

    private func ballColor(for n: Int) -> Color {
        let fibs: Set<Int> = [1, 2, 3, 5, 8, 13, 21, 34]
        if fibs.contains(n) { return .purple }
        if n % 2 == 1 { return .orange }
        if n <= 25 { return .blue }
        return .euroBlue
    }
}

struct EuroPatternCard: View {
    let pattern: EuroGoldenPattern

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(pattern.type)
                    .font(.subheadline.bold())
                Text(pattern.details)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            HStack(spacing: 2) {
                ForEach(pattern.numbers, id: \.self) { n in
                    BallView(number: n, size: 24, color: pattern.type.contains("Fibonacci") ? .purple : .euroBlue)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
