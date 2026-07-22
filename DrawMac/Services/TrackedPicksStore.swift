import Foundation

@MainActor
class TrackedPicksStore: ObservableObject {
    @Published var picks: [TrackedPick] = []
    @Published var learningData = LearningData()
    @Published var lastGeneratedLotto: [GeneratedLine] = []
    @Published var lastGeneratedEuro: [EuroGeneratedLine] = []

    private var picksURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("tracked_picks.json")
    }

    private var learningURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("learning_data.json")
    }

    private var generatedURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("generated_lines.json")
    }

    init() {
        loadPicks()
        loadLearning()
        loadGenerated()
    }

    // MARK: - Save predictions

    func saveTopPicks(_ lines: [GeneratedLine], game: String, generatorType: String) {
        let top10 = Array(lines.prefix(10))
        for line in top10 {
            let pick = TrackedPick(
                game: game,
                generatorType: generatorType,
                numbers: line.numbers,
                bonus: line.bonus,
                score: line.patternScore
            )
            picks.append(pick)
        }
        persistPicks()
    }

    func saveTopEuroPicks(_ lines: [EuroGeneratedLine], game: String, generatorType: String) {
        let top10 = Array(lines.prefix(10))
        for line in top10 {
            let pick = TrackedPick(
                game: game,
                generatorType: generatorType,
                numbers: line.numbers,
                stars: line.stars,
                score: line.patternScore
            )
            picks.append(pick)
        }
        persistPicks()
    }

    func saveTopGoldenPicks(_ lines: [GoldenLine], game: String, generatorType: String) {
        let top10 = Array(lines.prefix(10))
        for line in top10 {
            let pick = TrackedPick(
                game: game,
                generatorType: generatorType,
                numbers: line.numbers,
                bonus: line.bonus,
                score: Int(line.score)
            )
            picks.append(pick)
        }
        persistPicks()
    }

    func saveTopEuroGoldenPicks(_ lines: [EuroGoldenLine], game: String, generatorType: String) {
        let top10 = Array(lines.prefix(10))
        for line in top10 {
            let pick = TrackedPick(
                game: game,
                generatorType: generatorType,
                numbers: line.numbers,
                stars: line.stars,
                score: Int(line.score)
            )
            picks.append(pick)
        }
        persistPicks()
    }

    // MARK: - Compare against draws

    func compareLottoPicks(draws: [LottoDraw]) {
        var updated = false
        for i in picks.indices {
            guard picks[i].game == "Lotto", picks[i].matchCount == nil else { continue }
            for draw in draws {
                let matched = Set(picks[i].numbers).intersection(Set(draw.numbers))
                if !matched.isEmpty {
                    picks[i].matchedNumbers = Array(matched)
                    picks[i].matchCount = matched.count
                    picks[i].bonusMatched = picks[i].bonus == draw.bonus
                    picks[i].drawDate = draw.date
                    picks[i].prizeTier = lottoPrizeTier(matchCount: matched.count, bonusMatched: picks[i].bonusMatched ?? false)
                    updated = true
                    break
                }
            }
        }
        if updated {
            persistPicks()
            updateLearningData()
        }
    }

    func compareEuroPicks(draws: [EuroDraw]) {
        var updated = false
        for i in picks.indices {
            guard picks[i].game == "EuroMillions", picks[i].matchCount == nil else { continue }
            for draw in draws {
                let matchedNums = Set(picks[i].numbers).intersection(Set(draw.numbers))
                let matchedStars = Set(picks[i].stars).intersection(Set(draw.stars))
                if !matchedNums.isEmpty || !matchedStars.isEmpty {
                    picks[i].matchedNumbers = Array(matchedNums)
                    picks[i].matchedStars = Array(matchedStars)
                    picks[i].matchCount = matchedNums.count
                    picks[i].drawDate = draw.date
                    picks[i].prizeTier = euroPrizeTier(mainMatches: matchedNums.count, starMatches: matchedStars.count)
                    updated = true
                    break
                }
            }
        }
        if updated {
            persistPicks()
            updateLearningData()
        }
    }

    // MARK: - Prize tiers

    private func lottoPrizeTier(matchCount: Int, bonusMatched: Bool) -> String {
        switch matchCount {
        case 6: return "Jackpot"
        case 5 where bonusMatched: return "Match 5 + Bonus"
        case 5: return "Match 5"
        case 4: return "Match 4"
        case 3: return "Match 3"
        default: return "No win"
        }
    }

    private func euroPrizeTier(mainMatches: Int, starMatches: Int) -> String {
        switch (mainMatches, starMatches) {
        case (5, 2): return "Jackpot"
        case (5, 1): return "Match 5 + 1 Star"
        case (5, 0): return "Match 5"
        case (4, 2): return "Match 4 + 2 Stars"
        case (4, 1): return "Match 4 + 1 Star"
        case (3, 2): return "Match 3 + 2 Stars"
        case (4, 0): return "Match 4"
        case (3, 1): return "Match 3 + 1 Star"
        case (2, 2): return "Match 2 + 2 Stars"
        case (3, 0): return "Match 3"
        case (1, 2): return "Match 1 + 2 Stars"
        case (0, 2): return "Match 2 Stars"
        default: return "No win"
        }
    }

    // MARK: - Learning

    private func updateLearningData() {
        var data = learningData
        let matchedPicks = picks.filter { $0.matchCount != nil }

        for pick in matchedPicks {
            guard let matchCount = pick.matchCount, matchCount > 0 else { continue }

            // Update number performance
            for num in pick.numbers {
                data.numberPerformance[num, default: 0] += matchCount
            }

            // Update range performance
            let lowCount = pick.numbers.filter { $0 <= 30 }.count
            let highCount = pick.numbers.filter { $0 > 30 }.count
            if lowCount > highCount {
                data.rangePerformance["low_heavy", default: 0] += matchCount
            } else if highCount > lowCount {
                data.rangePerformance["high_heavy", default: 0] += matchCount
            } else {
                data.rangePerformance["balanced", default: 0] += matchCount
            }

            // Update strategy performance
            data.strategyPerformance[pick.generatorType, default: 0] += matchCount
        }

        data.totalDraws = matchedPicks.count
        learningData = data
        persistLearning()
    }

    // MARK: - Learned generation

    func generateLearnedLottoLines(count: Int = 10) -> [GeneratedLine] {
        let data = learningData
        let numbers = Array(1...59)

        // Calculate weights based on learning
        var weights: [Double] = numbers.map { num in
            let perf = Double(data.numberPerformance[num] ?? 0)
            let base = 1.0
            return base + (perf * 0.1)
        }

        // Adjust for range preference
        let lowBias = Double(data.rangePerformance["low_heavy"] ?? 0)
        let highBias = Double(data.rangePerformance["high_heavy"] ?? 0)
        if lowBias > highBias {
            for i in 0..<30 { weights[i] *= 1.2 }
        } else if highBias > lowBias {
            for i in 30..<59 { weights[i] *= 1.2 }
        }

        let totalWeight = weights.reduce(0, +)
        let probabilities = weights.map { $0 / totalWeight }

        var lines: [GeneratedLine] = []
        var attempts = 0

        while lines.count < count && attempts < 10000 {
            attempts += 1
            var selected: Set<Int> = []
            while selected.count < 6 {
                let rand = Double.random(in: 0..<1)
                var cumulative = 0.0
                for (i, num) in numbers.enumerated() {
                    cumulative += probabilities[i]
                    if rand <= cumulative && !selected.contains(num) {
                        selected.insert(num)
                        break
                    }
                }
            }
            let line = selected.sorted()
            let oddCount = line.filter { $0 % 2 == 1 }.count
            let lowCount = line.filter { $0 <= 30 }.count
            guard oddCount >= 2 && oddCount <= 4, lowCount >= 2 && lowCount <= 4 else { continue }

            let score = data.numberPerformance.filter { line.contains($0.key) }.values.reduce(0, +)
            let hitRates = computeHitRatesForLearned(numbers: line)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDate(numbers: line, hitRates: hitRates)

            var bonus: Int
            repeat { bonus = Int.random(in: 1...59) } while selected.contains(bonus)

            lines.append(GeneratedLine(
                numbers: line,
                bonus: bonus,
                patternScore: score,
                hitRates: hitRates,
                bestDay: bestDay,
                expectedDate: expectedDate
            ))
        }

        return lines.sorted { $0.patternScore > $1.patternScore }
    }

    func generateLearnedEuroLines(count: Int = 10) -> [EuroGeneratedLine] {
        let data = learningData
        let numbers = Array(1...50)
        let stars = Array(1...12)

        var numWeights = numbers.map { num in
            1.0 + Double(data.numberPerformance[num] ?? 0) * 0.1
        }
        var starWeights = stars.map { star in
            1.0 + Double(data.numberPerformance[star + 100] ?? 0) * 0.1
        }

        let numTotal = numWeights.reduce(0, +)
        let starTotal = starWeights.reduce(0, +)
        let numProbs = numWeights.map { $0 / numTotal }
        let starProbs = starWeights.map { $0 / starTotal }

        var lines: [EuroGeneratedLine] = []
        var attempts = 0

        while lines.count < count && attempts < 10000 {
            attempts += 1
            var selectedNums: Set<Int> = []
            while selectedNums.count < 5 {
                let rand = Double.random(in: 0..<1)
                var cumulative = 0.0
                for (i, num) in numbers.enumerated() {
                    cumulative += numProbs[i]
                    if rand <= cumulative && !selectedNums.contains(num) {
                        selectedNums.insert(num)
                        break
                    }
                }
            }
            var selectedStars: Set<Int> = []
            while selectedStars.count < 2 {
                let rand = Double.random(in: 0..<1)
                var cumulative = 0.0
                for (i, star) in stars.enumerated() {
                    cumulative += starProbs[i]
                    if rand <= cumulative && !selectedStars.contains(star) {
                        selectedStars.insert(star)
                        break
                    }
                }
            }

            let sortedNums = selectedNums.sorted()
            let sortedStars = selectedStars.sorted()
            let score = data.numberPerformance.filter { sortedNums.contains($0.key) }.values.reduce(0, +)

            lines.append(EuroGeneratedLine(
                numbers: sortedNums,
                stars: sortedStars,
                patternScore: score,
                hitRates: EuroHitRates(totalWins: 0, matched3Main: 0, matched4Main: 0, matched5Main: 0, totalDraws: 0),
                bestDay: nil,
                expectedDate: nil
            ))
        }

        return lines.sorted { $0.patternScore > $1.patternScore }
    }

    private func computeHitRatesForLearned(numbers: [Int]) -> HitRates {
        HitRates(totalWins: 0, matched3: 0, matched4: 0, matched5: 0, matched5Bonus: 0, matched6: 0, totalDraws: 0)
    }

    private func computeBestDayAndExpectedDate(numbers: [Int], hitRates: HitRates) -> (String?, Date?) {
        (nil, nil)
    }

    // MARK: - Persistence

    private func loadPicks() {
        guard let data = try? Data(contentsOf: picksURL),
              let decoded = try? JSONDecoder().decode([TrackedPick].self, from: data) else { return }
        picks = decoded
    }

    func persistPicks() {
        guard let data = try? JSONEncoder().encode(picks) else { return }
        try? data.write(to: picksURL, options: .atomic)
    }

    func clearAll() {
        picks = []
        learningData = LearningData()
        lastGeneratedLotto = []
        lastGeneratedEuro = []
        persistPicks()
        persistLearning()
        persistGenerated()
    }

    private func loadLearning() {
        guard let data = try? Data(contentsOf: learningURL),
              let decoded = try? JSONDecoder().decode(LearningData.self, from: data) else { return }
        learningData = decoded
    }

    private func loadGenerated() {
        guard let data = try? Data(contentsOf: generatedURL),
              let decoded = try? JSONDecoder().decode(GeneratedLinesFile.self, from: data) else { return }
        lastGeneratedLotto = decoded.lotto
        lastGeneratedEuro = decoded.euro
    }

    private func persistGenerated() {
        let data = GeneratedLinesFile(lotto: lastGeneratedLotto, euro: lastGeneratedEuro)
        guard let encoded = try? JSONEncoder().encode(data) else { return }
        try? encoded.write(to: generatedURL, options: .atomic)
    }

    func saveGeneratedLotto(_ lines: [GeneratedLine]) {
        lastGeneratedLotto = lines
        persistGenerated()
    }

    func saveGeneratedEuro(_ lines: [EuroGeneratedLine]) {
        lastGeneratedEuro = lines
        persistGenerated()
    }

    private func persistLearning() {
        guard let data = try? JSONEncoder().encode(learningData) else { return }
        try? data.write(to: learningURL, options: .atomic)
    }

    // MARK: - Stats

    var totalTracked: Int { picks.count }
    var totalMatched: Int { picks.filter { $0.matchCount != nil && $0.matchCount! > 0 }.count }
    var bestMatch: Int { picks.compactMap { $0.matchCount }.max() ?? 0 }

    func picksForGame(_ game: String) -> [TrackedPick] {
        picks.filter { $0.game == game }
    }

    func picksForGenerator(_ type: String) -> [TrackedPick] {
        picks.filter { $0.generatorType == type }
    }
}

private struct GeneratedLinesFile: Codable {
    let lotto: [GeneratedLine]
    let euro: [EuroGeneratedLine]
}
