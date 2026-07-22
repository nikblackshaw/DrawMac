import SwiftUI

enum LearnedTab: String, CaseIterable, Identifiable {
    case generate = "Generate"
    case analysis = "Analysis"
    var id: Self { self }
}

struct LearnedExperienceView: View {
    @EnvironmentObject var lottoStore: LottoDataStore
    @EnvironmentObject var euroStore: EuroDataStore
    @EnvironmentObject var trackedStore: TrackedPicksStore
    @EnvironmentObject var savedStore: SavedPicksStore
    @State private var selectedTab: LearnedTab = .generate
    @AppStorage("learnedSelectedGame") private var selectedGame = "Lotto"
    @State private var isGenerating = false
    @State private var showingManualEntry = false
    @State private var showingClearAlert = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Learned Experience")
                    .font(.title2)
                    .fontWeight(.bold)
                Spacer()
                Picker("View", selection: $selectedTab) {
                    ForEach(LearnedTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 200)
            }

            switch selectedTab {
            case .generate:
                generateView
            case .analysis:
                AnalysisView()
                    .environmentObject(trackedStore)
            }
        }
        .padding()
        .sheet(isPresented: $showingManualEntry) {
            ManualEntryView(selectedGame: selectedGame, trackedStore: trackedStore)
        }
        .alert("Clear All Tracked Data?", isPresented: $showingClearAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Clear All", role: .destructive) {
                trackedStore.clearAll()
                savedStore.clearAll()
            }
        } message: {
            Text("This will delete all tracked picks, saved picks, and learning data for both Lotto and EuroMillions. This cannot be undone.")
        }
    }

    private var generateView: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button {
                    showingManualEntry = true
                } label: {
                    Label("Add Manually", systemImage: "plus.circle")
                }
                .buttonStyle(.bordered)
                Spacer()
                Picker("Game", selection: $selectedGame) {
                    Text("Lotto").tag("Lotto")
                    Text("EuroMillions").tag("EuroMillions")
                }
                .pickerStyle(.segmented)
                .frame(width: 200)
                Button(role: .destructive) {
                    showingClearAlert = true
                } label: {
                    Label("Clear All", systemImage: "trash")
                }
                .buttonStyle(.bordered)
            }

            if trackedStore.totalTracked == 0 {
                ContentUnavailableView(
                    "No Tracked Picks",
                    systemImage: "brain",
                    description: Text("Generate numbers in the Lotto or Euro tabs, star saved picks, or add numbers manually to start learning.")
                )
            } else {
                statsCard

                HStack {
                    Button(action: generateLearned) {
                        Label(isGenerating ? "Generating..." : "Generate from Experience", systemImage: "brain.head.profile")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.purple)
                    .disabled(isGenerating)
                    
                    Button {
                        showingManualEntry = true
                    } label: {
                        Label("Add Manually", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                }

                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Learned Predictions")
                        .font(.headline)
                    Text("Numbers generated using patterns learned from your tracked picks' historical performance.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .textSelection(.enabled)
                }
                ScrollView {
                    LazyVStack(spacing: 12) {
                        if selectedGame == "Lotto" {
                            ForEach(Array(trackedStore.lastGeneratedLotto.enumerated()), id: \.offset) { idx, line in
                                LearnedLottoRow(line: line, rank: idx + 1)
                            }
                        } else {
                            ForEach(Array(trackedStore.lastGeneratedEuro.enumerated()), id: \.offset) { idx, line in
                                LearnedEuroRow(line: line, rank: idx + 1)
                            }
                        }
                    }
                    .id(selectedGame)
                }
                .frame(minHeight: 40)

                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tracked Picks (\(trackedStore.totalTracked))")
                        .font(.headline)
                    Text("Number combinations monitored against real draw results to build learning data. Star picks in Lotto/Euro tabs, generate, or add manually to populate.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .textSelection(.enabled)
                }
                ScrollView {
                    LazyVStack(spacing: 8) {
                        let sorted = trackedStore.picksForGame(selectedGame)
                            .sorted {
                                let aManual = $0.generatorType == "manual"
                                let bManual = $1.generatorType == "manual"
                                if aManual != bManual { return aManual }
                                return ($0.score ?? 0) > ($1.score ?? 0)
                            }
                        ForEach(Array(sorted.enumerated()), id: \.element.id) { idx, pick in
                            TrackedPickRow(pick: pick, index: idx + 1)
                        }
                    }
                }
            }
            Spacer()
        }
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Learning Stats")
                .font(.headline)
            HStack(spacing: 20) {
                StatBox(title: "Tracked", value: "\(trackedStore.totalTracked)")
                StatBox(title: "Matched", value: "\(trackedStore.totalMatched)")
                StatBox(title: "Best Match", value: "\(trackedStore.bestMatch)")
                StatBox(title: "Top Numbers", value: topNumbersText)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .cornerRadius(10)
    }

    private var topNumbersText: String {
        let data = trackedStore.learningData
        let sorted = data.numberPerformance.sorted { $0.value > $1.value }
        return sorted.prefix(5).map { "\($0.key)" }.joined(separator: ", ")
    }

    private func generateLearned() {
        trackedStore.saveGeneratedLotto(trackedStore.generateLearnedLottoLines(count: 10))
        trackedStore.saveGeneratedEuro(trackedStore.generateLearnedEuroLines(count: 10))
    }
}

struct LearnedLottoRow: View {
    let line: GeneratedLine
    let rank: Int

    var body: some View {
        HStack {
            Text("#\(rank)")
                .scaledFont(11)
                .foregroundColor(.secondary)
                .frame(width: 30)
            HStack(spacing: 4) {
                ForEach(line.numbers, id: \.self) { num in
                    BallView(number: num, size: 32, color: .red)
                }
                if line.bonus > 0 {
                    Text("+")
                        .scaledFont(11)
                        .foregroundColor(.secondary)
                    BallView(number: line.bonus, size: 28, color: .teal)
                }
            }
            .textSelection(.enabled)
            Spacer()
            if line.patternScore > 0 {
                Text("Score: \(line.patternScore)")
                    .scaledFont(11)
                    .foregroundColor(.secondary)
                    .textSelection(.enabled)
            }
        }
        .padding(.vertical, 4)
    }
}

struct LearnedEuroRow: View {
    let line: EuroGeneratedLine
    let rank: Int

    var body: some View {
        HStack {
            Text("#\(rank)")
                .scaledFont(11)
                .foregroundColor(.secondary)
                .frame(width: 30)
            HStack(spacing: 4) {
                ForEach(line.numbers, id: \.self) { num in
                    BallView(number: num, size: 32, color: .blue)
                }
                Text("+")
                    .scaledFont(11)
                ForEach(line.stars, id: \.self) { star in
                    BallView(number: star, size: 28, color: .yellow)
                }
            }
            .textSelection(.enabled)
            Spacer()
            if line.patternScore > 0 {
                Text("Score: \(line.patternScore)")
                    .scaledFont(11)
                    .foregroundColor(.secondary)
                    .textSelection(.enabled)
            }
        }
        .padding(.vertical, 4)
    }
}

struct StatBox: View {
    let title: String
    let value: String

    var body: some View {
        VStack {
            Text(value)
                .scaledFont(15, weight: .bold)
                .textSelection(.enabled)
            Text(title)
                .scaledFont(11)
                .foregroundColor(.secondary)
        }
        .frame(minWidth: 80)
    }
}

struct TrackedPickRow: View {
    let pick: TrackedPick
    let index: Int
    @EnvironmentObject var trackedStore: TrackedPicksStore

    var body: some View {
        HStack {
            Text("#\(index)")
                .scaledFont(11)
                .foregroundColor(.secondary)
                .frame(width: 30)
                .textSelection(.enabled)

            HStack(spacing: 4) {
                let sortedNums = pick.numbers.sorted {
                    (trackedStore.learningData.numberPerformance[$0] ?? 0) >
                    (trackedStore.learningData.numberPerformance[$1] ?? 0)
                }
                ForEach(sortedNums, id: \.self) { num in
                    BallView(number: num, size: 28, color: pick.game == "EuroMillions" ? .euroBlue : .lottoRed)
                }
                if pick.game == "Lotto", let bonus = pick.bonus {
                    Text("+")
                        .scaledFont(11)
                        .foregroundColor(.secondary)
                    BallView(number: bonus, size: 24, color: .teal)
                }
                if pick.game == "EuroMillions" {
                    Text("+")
                        .scaledFont(11)
                        .foregroundColor(.secondary)
                    if pick.stars.isEmpty {
                        Text("—")
                            .scaledFont(11)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(pick.stars, id: \.self) { star in
                            EuroStarView(number: star, size: 24)
                        }
                    }
                }
            }
            .textSelection(.enabled)

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                if let score = pick.score {
                    Text("Score: \(score)")
                        .scaledFont(13, weight: .medium)
                        .foregroundColor(.secondary)
                }
                Text(pick.generatorType.capitalized)
                    .scaledFont(11)
                    .foregroundColor(.secondary)
                if let matchCount = pick.matchCount, matchCount > 0 {
                    Text("Matched: \(matchCount)")
                        .scaledFont(11)
                        .foregroundColor(.green)
                }
            }

            Button(role: .destructive) {
                trackedStore.picks.removeAll { $0.id == pick.id }
                trackedStore.persistPicks()
            } label: {
                Image(systemName: "trash")
                    .scaledFont(11)
                    .foregroundColor(.red)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
        .contextMenu {
            let nums = pick.numbers.map(String.init).joined(separator: ", ")
            let bonusStr = pick.bonus.map { " +\($0)" } ?? ""
            let starsStr = pick.stars.isEmpty ? "" : " + " + pick.stars.map(String.init).joined(separator: ", ")
            Button("Copy Numbers") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(nums + bonusStr + starsStr, forType: .string)
            }
        }
    }
}

struct ManualEntryView: View {
    let selectedGame: String
    @ObservedObject var trackedStore: TrackedPicksStore
    @Environment(\.dismiss) var dismiss
    @State private var lottoNumbers: [String] = Array(repeating: "", count: 6)
    @State private var euroNumbers: [String] = Array(repeating: "", count: 5)
    @State private var euroStars: [String] = Array(repeating: "", count: 2)
    @State private var errorMessage = ""

    private var isValid: Bool {
        if selectedGame == "Lotto" {
            let nums = lottoNumbers.compactMap { Int($0) }
            return nums.count == 6 && nums.allSatisfy { $0 >= 1 && $0 <= 59 } && Set(nums).count == 6
        } else {
            let nums = euroNumbers.compactMap { Int($0) }
            let stars = euroStars.compactMap { Int($0) }
            return nums.count == 5 && nums.allSatisfy { $0 >= 1 && $0 <= 50 } && Set(nums).count == 5
                && stars.count == 2 && stars.allSatisfy { $0 >= 1 && $0 <= 12 } && Set(stars).count == 2
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Add \(selectedGame) Numbers")
                    .font(.title2.bold())
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(.borderless)
            }

            if selectedGame == "Lotto" {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Enter 6 numbers (1-59)")
                        .font(.headline)
                    HStack(spacing: 8) {
                        ForEach(0..<6, id: \.self) { i in
                            TextField("—", text: $lottoNumbers[i])
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 50)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Enter 5 numbers (1-50)")
                        .font(.headline)
                    HStack(spacing: 8) {
                        ForEach(0..<5, id: \.self) { i in
                            TextField("—", text: $euroNumbers[i])
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 50)
                                .multilineTextAlignment(.center)
                        }
                    }
                    Text("Enter 2 stars (1-12)")
                        .font(.headline)
                    HStack(spacing: 8) {
                        ForEach(0..<2, id: \.self) { i in
                            TextField("—", text: $euroStars[i])
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 50)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
            }

            if !errorMessage.isEmpty {
                Text(errorMessage)
                    .foregroundColor(.red)
                    .font(.caption)
            }

            Button {
                if isValid {
                    addPick()
                } else {
                    errorMessage = "Please enter valid unique numbers in range."
                }
            } label: {
                Label("Add to Tracked", systemImage: "plus.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(selectedGame == "Lotto" ? .lottoRed : .euroBlue)

            Spacer()
        }
        .padding()
        .frame(width: 450, height: 350)
    }

    private func addPick() {
        if selectedGame == "Lotto" {
            let nums = lottoNumbers.compactMap { Int($0) }.sorted()
            let pick = TrackedPick(game: "Lotto", generatorType: "manual", numbers: nums)
            trackedStore.picks.append(pick)
            trackedStore.persistPicks()
        } else {
            let nums = euroNumbers.compactMap { Int($0) }.sorted()
            let stars = euroStars.compactMap { Int($0) }.sorted()
            let pick = TrackedPick(game: "EuroMillions", generatorType: "manual", numbers: nums, stars: stars)
            trackedStore.picks.append(pick)
            trackedStore.persistPicks()
        }
        dismiss()
    }
}
