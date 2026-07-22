import SwiftUI

struct LottoGeneratorView: View {
    @EnvironmentObject var store: LottoDataStore
    @EnvironmentObject var savedStore: SavedPicksStore
    @EnvironmentObject var trackedStore: TrackedPicksStore
    @State private var generatedLines: [GeneratedLine] = []
    @State private var showingHelp = false
    @State private var activeStrategy: String = ""
    @State private var isGenerating = false

    private var generateTask: Task<(), Never>? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: {
                    generate()
                }) {
                    if isGenerating {
                        ProgressView()
                    } else {
                        Label("Generate", systemImage: "wand.and.stars")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(isGenerating)

                Button("Best Odds") {
                    runStrategy("odds") { store.generateBestOdds(stats: store.stats, draws: store.draws) }
                }
                .buttonStyle(.bordered)
                .tint(activeStrategy == "odds" && !generatedLines.isEmpty ? .blue : .secondary)
                .disabled(isGenerating)
                Button("Best Score") {
                    runStrategy("score") { store.generateBestScore(stats: store.stats, draws: store.draws) }
                }
                .buttonStyle(.bordered)
                .tint(activeStrategy == "score" && !generatedLines.isEmpty ? .blue : .secondary)
                .disabled(isGenerating)
                Button("Best Combined") {
                    runStrategy("combined") { store.generateBestCombined(stats: store.stats, draws: store.draws) }
                }
                .buttonStyle(.bordered)
                .tint(activeStrategy == "combined" && !generatedLines.isEmpty ? .blue : .secondary)
                .disabled(isGenerating)
                Spacer()
                Button {
                    showingHelp.toggle()
                } label: {
                    Label("Help", systemImage: "questionmark.circle")
                }
                .buttonStyle(.borderless)
                .popover(isPresented: $showingHelp) {
                    helpPopover
                }
            }
            .padding()

            if generatedLines.isEmpty {
                Spacer()
                ContentUnavailableView("Click the Generate button", systemImage: "wand.and.stars",
                    description: Text("Generate number combinations based on historical frequency."))
                Spacer()
            } else {
                List {
                    ForEach(generatedLines) { line in
                        LottoLineCard(line: line, savedStore: savedStore, trackedStore: trackedStore)
                    }
                }
            }
        }
    }

    private func generate() {
        Task.detached {
            await MainActor.run { isGenerating = true; activeStrategy = "" }
            let lines = store.generateLines(stats: store.stats, draws: store.draws)
            await MainActor.run {
                generatedLines = lines
                trackedStore.saveTopPicks(lines, game: "Lotto", generatorType: "frequency")
                isGenerating = false
            }
        }
    }

    private func runStrategy(_ strategy: String, _ generator: @escaping () -> [GeneratedLine]) {
        Task.detached {
            await MainActor.run { isGenerating = true; activeStrategy = strategy }
            let lines = generator()
            await MainActor.run {
                generatedLines = lines
                trackedStore.saveTopPicks(lines, game: "Lotto", generatorType: strategy)
                isGenerating = false
            }
        }
    }

    private var helpPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Generation Strategies")
                .font(.headline)
            VStack(alignment: .leading, spacing: 8) {
                Text("1. Generate - Weighted random based on historical frequency")
                Text("2. Best Odds - Lines with best historical win ratio")
                Text("3. Best Score - Lines with best pattern score (odd/even, spread, etc.)")
                Text("4. Best Combined - Best combination of odds and score")
            }
            .font(.caption)
        }
        .padding()
        .frame(width: 300)
    }

}

struct LottoLineCard: View {
    let line: GeneratedLine
    @ObservedObject var savedStore: SavedPicksStore
    @ObservedObject var trackedStore: TrackedPicksStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(line.numbers, id: \.self) { n in
                    BallView(number: n, size: 32, color: .lottoRed)
                }
                Spacer()
                Button {
                    if savedStore.contains(line.numbers, bonus: line.bonus, game: "Lotto") {
                        if let existing = savedStore.picks.first(where: { $0.game == "Lotto" && $0.numbers == line.numbers && $0.bonus == line.bonus }) {
                            savedStore.remove(existing)
                        }
                    } else {
                        let pick = SavedPick(game: "Lotto", numbers: line.numbers, bonus: line.bonus, score: line.patternScore)
                        savedStore.save(pick)
                        let tracked = TrackedPick(game: "Lotto", generatorType: "manual", numbers: line.numbers, bonus: line.bonus, score: line.patternScore)
                        trackedStore.picks.append(tracked)
                        trackedStore.persistPicks()
                    }
                } label: {
                    Image(systemName: savedStore.contains(line.numbers, bonus: line.bonus, game: "Lotto") ? "star.fill" : "star")
                        .foregroundColor(.yellow)
                }
                .buttonStyle(.borderless)
                Button {
                    let pick = TrackedPick(game: "Lotto", generatorType: "frequency", numbers: line.numbers, bonus: line.bonus, score: line.patternScore)
                    trackedStore.picks.append(pick)
                    trackedStore.persistPicks()
                } label: {
                    Image(systemName: isTracked ? "brain.fill" : "brain")
                        .foregroundColor(.purple)
                }
                .buttonStyle(.borderless)
                Text("Score: \(line.patternScore)")
                    .font(.title3)
                    .foregroundColor(.secondary)
            }

            HStack {
                DetailRow(label: "Best Day", value: line.bestDay ?? "N/A")
                if let date = line.expectedDate {
                    DetailRow(label: "Expected Win", value: date.formatted(date: .abbreviated, time: .omitted))
                }
                DetailRow(label: "Historical Wins", value: "\(line.hitRates.totalWins)/\(line.hitRates.totalDraws)")
            }
            .font(.caption)

            DisclosureGroup("Breakdown") {
                HStack {
                    VStack(alignment: .leading) {
                        Text("3 matches: \(line.hitRates.matched3)")
                        Text("4 matches: \(line.hitRates.matched4)")
                    }
                    Spacer()
                    VStack(alignment: .leading) {
                        Text("5 matches: \(line.hitRates.matched5)")
                        Text("5+B: \(line.hitRates.matched5Bonus)")
                    }
                    Spacer()
                    Text("6 matches: \(line.hitRates.matched6)")
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var isTracked: Bool {
        trackedStore.picks.contains { $0.numbers == line.numbers && $0.game == "Lotto" }
    }
}
