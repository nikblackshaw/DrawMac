import SwiftUI

struct EuroGeneratorView: View {
    @EnvironmentObject var store: EuroDataStore
    @EnvironmentObject var savedStore: SavedPicksStore
    @EnvironmentObject var trackedStore: TrackedPicksStore
    @State private var generatedLines: [EuroGeneratedLine] = []
    @State private var showingHelp = false
    @State private var activeStrategy: String = ""
    @State private var isGenerating = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    generate()
                } label: {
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
                    description: Text("Generate EuroMillions combinations based on historical frequency."))
                Spacer()
            } else {
                List {
                    ForEach(generatedLines) { line in
                        EuroLineCard(line: line, savedStore: savedStore, trackedStore: trackedStore)
                    }
                }
            }
        }
    }

    private func generate() {
        isGenerating = true
        activeStrategy = ""
        Task.detached { [weak store] in
            guard let store, let stats = await store.stats else { return }
            let draws = await store.draws
            let lines = store.generateLines(stats: stats, draws: draws)
            await MainActor.run {
                generatedLines = lines
                trackedStore.saveTopEuroPicks(lines, game: "EuroMillions", generatorType: "frequency")
                isGenerating = false
            }
        }
    }

    private func runStrategy(_ strategy: String, _ generator: @escaping () -> [EuroGeneratedLine]) {
        isGenerating = true
        activeStrategy = strategy
        Task.detached {
            let lines = generator()
            await MainActor.run {
                generatedLines = lines
                trackedStore.saveTopEuroPicks(lines, game: "EuroMillions", generatorType: strategy)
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

struct EuroLineCard: View {
    let line: EuroGeneratedLine
    @ObservedObject var savedStore: SavedPicksStore
    @ObservedObject var trackedStore: TrackedPicksStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(line.numbers, id: \.self) { n in
                    BallView(number: n, size: 32, color: .euroBlue)
                }
                Text("+")
                    .font(.caption)
                    .foregroundColor(.secondary)
                ForEach(line.stars, id: \.self) { s in
                    EuroStarView(number: s, size: 28)
                }
                Spacer()
                Button {
                    if savedStore.contains(line.numbers, stars: line.stars, game: "EuroMillions") {
                        if let existing = savedStore.picks.first(where: { $0.game == "EuroMillions" && $0.numbers == line.numbers && $0.stars == line.stars }) {
                            savedStore.remove(existing)
                        }
                    } else {
                        let pick = SavedPick(game: "EuroMillions", numbers: line.numbers, stars: line.stars, score: line.patternScore)
                        savedStore.save(pick)
                        let starValues = Array(line.stars)
                        let tracked = TrackedPick(game: "EuroMillions", generatorType: "manual", numbers: line.numbers, stars: starValues, score: line.patternScore)
                        trackedStore.picks.append(tracked)
                        trackedStore.persistPicks()
                    }
                } label: {
                    Image(systemName: savedStore.contains(line.numbers, stars: line.stars, game: "EuroMillions") ? "star.fill" : "star")
                        .foregroundColor(.yellow)
                }
                .buttonStyle(.borderless)
                Button {
                    let pick = TrackedPick(game: "EuroMillions", generatorType: "frequency", numbers: line.numbers, stars: line.stars, score: line.patternScore)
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
                        Text("3 main matches: \(line.hitRates.matched3Main)")
                        Text("4 main matches: \(line.hitRates.matched4Main)")
                    }
                    Spacer()
                    Text("5 main matches: \(line.hitRates.matched5Main)")
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var isTracked: Bool {
        trackedStore.picks.contains { $0.numbers == line.numbers && $0.stars == line.stars && $0.game == "EuroMillions" }
    }
}
