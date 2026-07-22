import Foundation

struct GoldenPattern: Identifiable {
    let id = UUID()
    let type: String
    let numbers: [Int]
    let date: Date?
    let details: String
}

struct GoldenLine: Identifiable {
    let id = UUID()
    let numbers: [Int]
    let bonus: Int
    let score: Double
    let fibonacciCount: Int
    let goldenPairs: [(Int, Int, Double)]
    let oddCount: Int
    let lowCount: Int
}

@MainActor
class LottoDataStore: ObservableObject {
    @Published var draws: [LottoDraw] = []
    @Published var stats: DrawStats?
    @Published var isLoading = false
    @Published var goldenPatterns: [GoldenPattern] = []
    @Published var goldenPredictions: [GoldenLine] = []
    @Published var numberScores: [Int: Double] = [:]

    private let PHI = 1.618033988749895
    private let FIB = [1, 2, 3, 5, 8, 13, 21, 34]
    private let PRIMES = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59]
    private var allSeen: Set<String> = []
    private var accumulated: [GeneratedLine] = []
    private let accumulationLimit = 100

    enum ExpectedHorizon: String, CaseIterable, Identifiable {
        case week = "1 Week"
        case month = "1 Month"
        case threeMonths = "3 Months"
        case sixMonths = "6 Months"
        case year = "1 Year"
        var id: Self { self }
        var days: Int {
            switch self {
            case .week: return 7
            case .month: return 30
            case .threeMonths: return 90
            case .sixMonths: return 180
            case .year: return 365
            }
        }
    }

    func loadCSV() {
        isLoading = true
        Task { [weak self] in
            guard let self else { return }
            let url: URL
            let appSupportURL = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("lotto_history.csv")
            if let appSupportURL, FileManager.default.fileExists(atPath: appSupportURL.path) {
                url = appSupportURL
            } else if let bundleURL = Bundle.main.url(forResource: "lotto_history", withExtension: "csv") {
                url = bundleURL
            } else {
                isLoading = false
                return
            }
            do {
                let data = try String(contentsOf: url, encoding: .utf8)
                let parsed = parseCSV(data)
                draws = parsed.sorted { $0.date > $1.date }
                computeStats()
                isLoading = false
            } catch {
                isLoading = false
            }
        }
    }

    private func parseCSV(_ data: String) -> [LottoDraw] {
        var results: [LottoDraw] = []
        let cleaned = data.replacingOccurrences(of: "\r", with: "")
        let rows = cleaned.components(separatedBy: "\n").dropFirst()
        for row in rows where !row.isEmpty {
            let cols = row.components(separatedBy: ",")
            guard cols.count >= 13 else { continue }
            let dd = cols[2].trimmingCharacters(in: .whitespaces)
            let mmm = cols[3].trimmingCharacters(in: .whitespaces)
            let yyyy = cols[4].trimmingCharacters(in: .whitespaces)
            let dateStr = "\(dd) \(mmm) \(yyyy)"
            let nums = cols[5...10].compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            let bonus = Int(cols[11].trimmingCharacters(in: .whitespaces)) ?? 0
            let jackpot = cols[12].trimmingCharacters(in: .whitespaces)
            if nums.count == 6 {
                results.append(LottoDraw(dateString: dateStr, numbers: nums.sorted(), bonus: bonus, jackpot: jackpot))
            }
        }
        return results
    }

    private func computeStats() {
        var freq: [Int: Int] = [:]
        for draw in draws {
            for num in draw.numbers {
                freq[num, default: 0] += 1
            }
        }
        let sortedNums = freq.sorted { $0.key < $1.key }
        let mostFreqNums = sortedNums.sorted { $0.value > $1.value }.prefix(10).map { ($0.key, $0.value) }
        let leastFreqNums = sortedNums.sorted { $0.value < $1.value }.prefix(10).map { ($0.key, $0.value) }
        stats = DrawStats(
            numberFrequencies: freq,
            totalDraws: draws.count,
            mostFrequentNumbers: Array(mostFreqNums),
            leastFrequentNumbers: Array(leastFreqNums)
        )
        computeGoldenAnalysis()
    }

    private func computeGoldenAnalysis() {
        // Bayesian frequency scores
        let alpha = 1.0
        var counts: [Int: Int] = [:]
        for draw in draws {
            for num in draw.numbers {
                counts[num, default: 0] += 1
            }
        }
        let totalObserved = counts.values.reduce(0, +)

        // Combined scoring for each number
        var scores: [Int: Double] = [:]
        for n in 1...59 {
            let c = counts[n] ?? 0
            let bayesian = (Double(c) + alpha) / (Double(totalObserved) + 59 * alpha)

            // Fibonacci score
            let fibScore = FIB.contains(n) ? 0.8 : (isGoldenRatioWithFib(n) ? 0.5 : 0.2)

            // Spiral score (simplified)
            let spiralScore = computeSpiralScore(for: n)

            // Rectangle score
            let rectScore = computeRectangleScore(for: n)

            // Number theory score
            let ntScore = computeNumberTheoryScore(for: n)

            // Recency score (last 50 draws)
            let recentDraws = Array(draws.suffix(50))
            let recentCount = recentDraws.filter { $0.numbers.contains(n) }.count
            let recencyScore = Double(recentCount) * 0.1

            // Combined score
            scores[n] = bayesian * 30 + fibScore * 20 + spiralScore * 15 + rectScore * 15 + ntScore * 10 + recencyScore * 10
        }
        numberScores = scores

        // Find golden patterns
        goldenPatterns = []
        findFibonacciPairs()
        findGoldenRatioPairs()
        findGoldenRectangles()
    }

    private func isGoldenRatioWithFib(_ n: Int) -> Bool {
        for f in FIB {
            let ratio = Double(max(n, f)) / Double(min(n, f))
            if abs(ratio - PHI) < 0.1 { return true }
        }
        return false
    }

    private func computeSpiralScore(for n: Int) -> Double {
        var score = 0.0
        let goldenAngle = 137.508
        for startN in stride(from: 5, through: 55, by: 5) {
            for i in 0..<8 {
                let angle = Double(i) * goldenAngle
                let offset = Int(5 * sin(angle * .pi / 180))
                let targetN = startN + offset
                if targetN == n {
                    score += 0.3
                }
            }
        }
        return min(score, 20)
    }

    private func computeRectangleScore(for n: Int) -> Double {
        var score = 0.0
        for i in stride(from: 0, to: min(draws.count, 100), by: 3) {
            for j in stride(from: i + 3, to: min(draws.count, i + 30), by: 3) {
                let nums1 = Set(draws[i].numbers)
                let nums2 = Set(draws[j].numbers)
                let common = nums1.intersection(nums2)
                if common.contains(n) && common.count >= 2 {
                    for c in common where c != n {
                        let width = abs(n - c)
                        let height = Double(draws[j].date.timeIntervalSince(draws[i].date)) / (30 * 24 * 3600)
                        if width > 0 && height > 0 {
                            let ratio = max(Double(width), height) / min(Double(width), height)
                            if abs(ratio - PHI) < 0.3 {
                                score += 0.4
                            }
                        }
                    }
                }
            }
        }
        return min(score, 20)
    }

    private func computeNumberTheoryScore(for n: Int) -> Double {
        var score = 0.1
        if PRIMES.contains(n) { score += 0.3 }
        let divisors = (1...n).filter { n % $0 == 0 }.count
        if divisors >= 4 { score += 0.2 }
        // Sum of two squares check
        for i in 1...Int(sqrt(Double(n))) {
            let remainder = n - i * i
            let sqrtRem = Int(sqrt(Double(remainder)))
            if sqrtRem * sqrtRem == remainder {
                score += 0.15
                break
            }
        }
        return score
    }

    private func findFibonacciPairs() {
        for draw in draws.suffix(100) {
            let fibNums = draw.numbers.filter { FIB.contains($0) }
            if fibNums.count >= 2 {
                for i in 0..<fibNums.count {
                    for j in (i+1)..<fibNums.count {
                        goldenPatterns.append(GoldenPattern(
                            type: "Fibonacci Pair",
                            numbers: [fibNums[i], fibNums[j]],
                            date: draw.date,
                            details: "Both Fibonacci numbers"
                        ))
                        if goldenPatterns.count >= 30 { return }
                    }
                }
            }
        }
    }

    private func findGoldenRatioPairs() {
        for draw in draws.suffix(100) {
            for i in 0..<draw.numbers.count {
                for j in (i+1)..<draw.numbers.count {
                    let n1 = draw.numbers[i]
                    let n2 = draw.numbers[j]
                    let ratio = Double(max(n1, n2)) / Double(min(n1, n2))
                    if abs(ratio - PHI) < 0.15 {
                        goldenPatterns.append(GoldenPattern(
                            type: "Golden Ratio Pair",
                            numbers: [n1, n2],
                            date: draw.date,
                            details: String(format: "Ratio: %.3f (φ=%.4f)", ratio, PHI)
                        ))
                        if goldenPatterns.count >= 60 { return }
                    }
                }
            }
        }
    }

    private func findGoldenRectangles() {
        var count = 0
        for i in stride(from: 0, to: min(draws.count, 50), by: 3) {
            for j in stride(from: i + 3, to: min(draws.count, i + 30), by: 3) {
                let nums1 = Set(draws[i].numbers)
                let nums2 = Set(draws[j].numbers)
                let common = nums1.intersection(nums2)
                if common.count >= 2 {
                    let commonArr = common.sorted()
                    for k in 0..<commonArr.count {
                        for l in (k+1)..<commonArr.count {
                            let width = abs(commonArr[k] - commonArr[l])
                            let height = Double(draws[j].date.timeIntervalSince(draws[i].date)) / (30 * 24 * 3600)
                            if width > 0 && height > 0 {
                                let ratio = max(Double(width), height) / min(Double(width), height)
                                if abs(ratio - PHI) < 0.3 {
                                    goldenPatterns.append(GoldenPattern(
                                        type: "Golden Rectangle",
                                        numbers: [commonArr[k], commonArr[l]],
                                        date: draws[i].date,
                                        details: String(format: "Ratio: %.3f", ratio)
                                    ))
                                    count += 1
                                    if count >= 10 { return }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    func generateGoldenPredictions(count: Int = 10) -> [GoldenLine] {
        guard !numberScores.isEmpty else { return [] }

        var lines: [GoldenLine] = []
        var attempts = 0

        while lines.count < count && attempts < 10000 {
            attempts += 1
            let (line, bonus) = generateWeightedLine()
            if validateLine(line) {
                let score = numberScores.filter { line.contains($0.key) }.values.reduce(0, +)
                let fibCount = line.filter { FIB.contains($0) }.count
                let goldenPairs = findGoldenPairsInLine(line)
                let oddCount = line.filter { $0 % 2 == 1 }.count
                let lowCount = line.filter { $0 <= 30 }.count

                lines.append(GoldenLine(
                    numbers: line,
                    bonus: bonus,
                    score: score,
                    fibonacciCount: fibCount,
                    goldenPairs: goldenPairs,
                    oddCount: oddCount,
                    lowCount: lowCount
                ))
            }
        }

        goldenPredictions = lines.sorted { $0.score > $1.score }
        return goldenPredictions
    }

    func generateGoldenLinesBatch(count: Int = 20) -> [GoldenLine] {
        guard !numberScores.isEmpty else { return [] }

        var lines: [GoldenLine] = []
        var attempts = 0

        while lines.count < count && attempts < 10000 {
            attempts += 1
            let (line, bonus) = generateWeightedLine()
            if validateLine(line) {
                let score = numberScores.filter { line.contains($0.key) }.values.reduce(0, +)
                let fibCount = line.filter { FIB.contains($0) }.count
                let goldenPairs = findGoldenPairsInLine(line)
                let oddCount = line.filter { $0 % 2 == 1 }.count
                let lowCount = line.filter { $0 <= 30 }.count

                lines.append(GoldenLine(
                    numbers: line,
                    bonus: bonus,
                    score: score,
                    fibonacciCount: fibCount,
                    goldenPairs: goldenPairs,
                    oddCount: oddCount,
                    lowCount: lowCount
                ))
            }
        }

        return lines
    }

    private func generateWeightedLine() -> (numbers: [Int], bonus: Int) {
        let numbers = Array(1...59)
        let weights = numbers.map { numberScores[$0] ?? 1.0 }
        let totalWeight = weights.reduce(0, +)
        let probabilities = weights.map { $0 / totalWeight }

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

        var bonus: Int
        repeat {
            bonus = Int.random(in: 1...59)
        } while selected.contains(bonus)

        return (selected.sorted(), bonus)
    }

    private func validateLine(_ line: [Int]) -> Bool {
        let oddCount = line.filter { $0 % 2 == 1 }.count
        guard oddCount >= 2 && oddCount <= 4 else { return false }

        let lowCount = line.filter { $0 <= 30 }.count
        guard lowCount >= 2 && lowCount <= 4 else { return false }

        let fibCount = line.filter { FIB.contains($0) }.count
        guard fibCount >= 1 else { return false }

        let hasGoldenPair = findGoldenPairsInLine(line).count > 0
        guard hasGoldenPair else { return false }

        return true
    }

    private func findGoldenPairsInLine(_ line: [Int]) -> [(Int, Int, Double)] {
        var pairs: [(Int, Int, Double)] = []
        for i in 0..<line.count {
            for j in (i+1)..<line.count {
                let ratio = Double(max(line[i], line[j])) / Double(min(line[i], line[j]))
                if abs(ratio - PHI) < 0.15 {
                    pairs.append((line[i], line[j], ratio))
                }
            }
        }
        return pairs
    }

    func generateLines(count: Int = 10) -> [GeneratedLine] {
        guard let stats = stats else { return [] }
        let lines = (0..<count).map { _ in
            let numbers = generateOneLine(stats: stats)
            let patternScore = calculatePatternScore(numbers)
            let rates = computeHitRates(numbers: numbers)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDate(numbers: numbers, hitRates: rates)
            return GeneratedLine(numbers: numbers, bonus: 0, patternScore: patternScore, hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
        }.sorted { $0.patternScore > $1.patternScore }
        accumulate(lines)
        return lines
    }

    private func keyFor(line: GeneratedLine) -> String {
        line.numbers.map(String.init).joined(separator: "-")
    }

    private func accumulate(_ newLines: [GeneratedLine]) {
        for line in newLines {
            let k = keyFor(line: line)
            if allSeen.insert(k).inserted {
                accumulated.append(line)
            }
        }
        if accumulated.count > accumulationLimit {
            accumulated.removeLast(accumulated.count - accumulationLimit)
        }
    }

    private func bestFromAccumulated(count: Int, sortBy: (GeneratedLine, GeneratedLine) -> Bool) -> [GeneratedLine] {
        let sorted = accumulated.sorted(by: sortBy)
        return Array(sorted.prefix(count))
    }

    private func oddsScore(for rates: HitRates) -> Int {
        let ratio = rates.totalWins > 0 ? Double(rates.totalDraws) / Double(rates.totalWins) : 999
        return max(0, Int(100 - ratio * 0.5))
    }

    nonisolated func generateBestOdds(stats: DrawStats?, draws: [LottoDraw], count: Int = 10, maxAttempts: Int = 2000) -> [GeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [GeneratedLine] = []
        var seen: Set<String> = []
        for _ in 0..<maxAttempts {
            let numbers = generateOneLineNonisolated(stats: stats)
            let rates = computeHitRatesNonisolated(numbers: numbers, draws: draws)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDateNonisolated(numbers: numbers, hitRates: rates, draws: draws)
            let line = GeneratedLine(numbers: numbers, bonus: 0, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = line.numbers.map(String.init).joined(separator: "-")
            if seen.contains(k) { continue }
            seen.insert(k)
            newLines.append(line)
        }
        return newLines.sorted {
            let r1 = $0.hitRates.totalWins > 0 ? Double($0.hitRates.totalDraws) / Double($0.hitRates.totalWins) : 999
            let r2 = $1.hitRates.totalWins > 0 ? Double($1.hitRates.totalDraws) / Double($1.hitRates.totalWins) : 999
            return max(0, Int(100 - r1 * 0.5)) > max(0, Int(100 - r2 * 0.5))
        }.prefix(count).map { $0 }
    }

    nonisolated func generateBestScore(stats: DrawStats?, draws: [LottoDraw], count: Int = 10, maxAttempts: Int = 2000) -> [GeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [GeneratedLine] = []
        var seen: Set<String> = []
        for _ in 0..<maxAttempts {
            let numbers = generateOneLineNonisolated(stats: stats)
            let rates = computeHitRatesNonisolated(numbers: numbers, draws: draws)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDateNonisolated(numbers: numbers, hitRates: rates, draws: draws)
            let line = GeneratedLine(numbers: numbers, bonus: 0, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = line.numbers.map(String.init).joined(separator: "-")
            if seen.contains(k) { continue }
            seen.insert(k)
            newLines.append(line)
        }
        return newLines.sorted { $0.patternScore > $1.patternScore }.prefix(count).map { $0 }
    }

    nonisolated func generateBestCombined(stats: DrawStats?, draws: [LottoDraw], count: Int = 10, maxAttempts: Int = 2000) -> [GeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [GeneratedLine] = []
        var seen: Set<String> = []
        for _ in 0..<maxAttempts {
            let numbers = generateOneLineNonisolated(stats: stats)
            let rates = computeHitRatesNonisolated(numbers: numbers, draws: draws)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDateNonisolated(numbers: numbers, hitRates: rates, draws: draws)
            let line = GeneratedLine(numbers: numbers, bonus: 0, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = line.numbers.map(String.init).joined(separator: "-")
            if seen.contains(k) { continue }
            seen.insert(k)
            newLines.append(line)
        }
        return newLines.sorted {
            let s1 = $0.patternScore + ($0.hitRates.totalWins > 0 ? max(0, Int(100 - Double($0.hitRates.totalDraws) / Double($0.hitRates.totalWins) * 0.5)) : 0)
            let s2 = $1.patternScore + ($1.hitRates.totalWins > 0 ? max(0, Int(100 - Double($1.hitRates.totalDraws) / Double($1.hitRates.totalWins) * 0.5)) : 0)
            return s1 > s2
        }.prefix(count).map { $0 }
    }

    nonisolated func generateLines(stats: DrawStats?, draws: [LottoDraw], count: Int = 10) -> [GeneratedLine] {
        guard let stats = stats else { return [] }
        return (0..<count).map { _ in
            let numbers = generateOneLineNonisolated(stats: stats)
            let patternScore = calculatePatternScore(numbers)
            let rates = computeHitRatesNonisolated(numbers: numbers, draws: draws)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDateNonisolated(numbers: numbers, hitRates: rates, draws: draws)
            return GeneratedLine(numbers: numbers, bonus: 0, patternScore: patternScore, hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
        }.sorted { $0.patternScore > $1.patternScore }
    }

    nonisolated private func generateOneLineNonisolated(stats: DrawStats) -> [Int] {
        var weightedPool: [Int] = []
        for num in 1...49 {
            let freq = stats.numberFrequencies[num] ?? 0
            weightedPool.append(contentsOf: Array(repeating: num, count: max(1, freq)))
        }
        var selected: Set<Int> = []
        while selected.count < 6 {
            selected.insert(weightedPool.randomElement() ?? Int.random(in: 1...49))
        }
        return selected.sorted()
    }

    nonisolated private func computeHitRatesNonisolated(numbers: [Int], draws: [LottoDraw]) -> HitRates {
        let numsSet = Set(numbers)
        var wins = 0, m3 = 0, m4 = 0, m5 = 0, m5b = 0, m6 = 0
        for draw in draws {
            let drawSet = Set(draw.numbers)
            let match = numsSet.intersection(drawSet).count
            switch match {
            case 6: m6 += 1; wins += 1
            case 5: if draw.bonus > 0 { m5b += 1; wins += 1 } else { m5 += 1; wins += 1 }
            case 4: m4 += 1; wins += 1
            case 3: m3 += 1; wins += 1
            default: break
            }
        }
        return HitRates(totalWins: wins, matched3: m3, matched4: m4, matched5: m5, matched5Bonus: m5b, matched6: m6, totalDraws: draws.count)
    }

    nonisolated private func computeBestDayAndExpectedDateNonisolated(numbers: [Int], hitRates: HitRates, draws: [LottoDraw]) -> (String?, Date?) {
        guard hitRates.totalWins > 0, !draws.isEmpty else { return (nil, nil) }
        let numsSet = Set(numbers)
        var wedWins = 0, satWins = 0
        let cal = Calendar.current
        for draw in draws {
            let drawSet = Set(draw.numbers)
            let match = numsSet.intersection(drawSet).count
            guard match >= 3 else { continue }
            let weekday = cal.component(.weekday, from: draw.date)
            if weekday == 4 { wedWins += 1 } else if weekday == 7 { satWins += 1 }
        }
        let bestDay = wedWins >= satWins ? "Wed" : "Sat"
        let bestWeekday = bestDay == "Wed" ? 4 : 7
        let today = Date()
        let weekday = cal.component(.weekday, from: today)
        var daysToAdd = (bestWeekday - weekday + 7) % 7
        if daysToAdd == 0 { daysToAdd = 7 }
        let firstPlay = cal.date(byAdding: .day, value: daysToAdd, to: today)!
        let oddsRatio = Double(draws.count) / Double(hitRates.totalWins)
        let expectedDays = (oddsRatio - 1) * 3.5
        let expectedDate = cal.date(byAdding: .day, value: Int(expectedDays.rounded()), to: firstPlay)!
        return (bestDay, expectedDate)
    }

    func generateBestOdds(count: Int = 10, maxAttempts: Int = 2000) -> [GeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [GeneratedLine] = []
        for _ in 0..<maxAttempts {
            let numbers = generateOneLine(stats: stats)
            let rates = computeHitRates(numbers: numbers)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDate(numbers: numbers, hitRates: rates)
            let line = GeneratedLine(numbers: numbers, bonus: 0, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = keyFor(line: line)
            if allSeen.contains(k) { continue }
            newLines.append(line)
        }
        accumulate(newLines)
        return bestFromAccumulated(count: count) { oddsScore(for: $0.hitRates) > oddsScore(for: $1.hitRates) }
    }

    func generateBestScore(count: Int = 10, maxAttempts: Int = 2000) -> [GeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [GeneratedLine] = []
        for _ in 0..<maxAttempts {
            let numbers = generateOneLine(stats: stats)
            let rates = computeHitRates(numbers: numbers)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDate(numbers: numbers, hitRates: rates)
            let line = GeneratedLine(numbers: numbers, bonus: 0, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = keyFor(line: line)
            if allSeen.contains(k) { continue }
            newLines.append(line)
        }
        accumulate(newLines)
        return bestFromAccumulated(count: count) { $0.patternScore > $1.patternScore }
    }

    func generateBestCombined(count: Int = 10, maxAttempts: Int = 2000) -> [GeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [GeneratedLine] = []
        for _ in 0..<maxAttempts {
            let numbers = generateOneLine(stats: stats)
            let rates = computeHitRates(numbers: numbers)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDate(numbers: numbers, hitRates: rates)
            let line = GeneratedLine(numbers: numbers, bonus: 0, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = keyFor(line: line)
            if allSeen.contains(k) { continue }
            newLines.append(line)
        }
        accumulate(newLines)
        return bestFromAccumulated(count: count) {
            ($0.patternScore + oddsScore(for: $0.hitRates)) > ($1.patternScore + oddsScore(for: $1.hitRates))
        }
    }

    private func computeHitRates(numbers: [Int]) -> HitRates {
        let numsSet = Set(numbers)
        var wins = 0
        var m3 = 0, m4 = 0, m5 = 0, m5b = 0, m6 = 0
        for draw in draws {
            let drawSet = Set(draw.numbers)
            let match = numsSet.intersection(drawSet).count
            switch match {
            case 6: m6 += 1; wins += 1
            case 5:
                if draw.bonus != 0 && draw.numbers.contains(draw.bonus) { } // bonus not in main nums
                if draw.bonus > 0 {
                    m5b += 1; wins += 1
                } else {
                    m5 += 1; wins += 1
                }
            case 4: m4 += 1; wins += 1
            case 3: m3 += 1; wins += 1
            default: break
            }
        }
        return HitRates(totalWins: wins, matched3: m3, matched4: m4, matched5: m5, matched5Bonus: m5b, matched6: m6, totalDraws: draws.count)
    }

    private func generateOneLine(stats: DrawStats) -> [Int] {
        var weightedPool: [Int] = []
        for num in 1...49 {
            let freq = stats.numberFrequencies[num] ?? 0
            weightedPool.append(contentsOf: Array(repeating: num, count: max(1, freq)))
        }
        var selected: Set<Int> = []
        while selected.count < 6 {
            selected.insert(weightedPool.randomElement() ?? Int.random(in: 1...49))
        }
        return selected.sorted()
    }

    nonisolated private func calculatePatternScore(_ numbers: [Int]) -> Int {
        var score = 0

        let oddCount = numbers.filter { $0 % 2 == 1 }.count
        score += max(0, 25 - abs(3 - oddCount) * 8)

        let lowCount = numbers.filter { $0 <= 24 }.count
        score += max(0, 25 - abs(3 - lowCount) * 8)

        let sum = numbers.reduce(0, +)
        if (100...180).contains(sum) {
            score += 20
        } else if (80...200).contains(sum) {
            score += 10
        }

        var consecutive = 0
        for i in 0..<numbers.count - 1 {
            if numbers[i + 1] - numbers[i] == 1 { consecutive += 1 }
        }
        score += max(0, 15 - consecutive * 8)

        let spread = numbers.last! - numbers.first!
        if spread >= 40 { score += 15 }
        else if spread >= 30 { score += 10 }
        else if spread >= 20 { score += 5 }

        return min(100, score)
    }

    private func computeBestDayAndExpectedDate(numbers: [Int], hitRates: HitRates) -> (String?, Date?) {
        guard hitRates.totalWins > 0, draws.count > 0 else { return (nil, nil) }
        let numsSet = Set(numbers)
        var wedWins = 0
        var satWins = 0
        let cal = Calendar.current

        for draw in draws {
            let drawSet = Set(draw.numbers)
            let match = numsSet.intersection(drawSet).count
            guard match >= 3 else { continue }
            let weekday = cal.component(.weekday, from: draw.date)
            if weekday == 4 { wedWins += 1 }
            else if weekday == 7 { satWins += 1 }
        }

        let bestDay = wedWins >= satWins ? "Wed" : "Sat"
        let bestWeekday = bestDay == "Wed" ? 4 : 7
        let today = Date()
        let weekday = cal.component(.weekday, from: today)
        var daysToAdd = (bestWeekday - weekday + 7) % 7
        if daysToAdd == 0 { daysToAdd = 7 }
        let firstPlay = cal.date(byAdding: .day, value: daysToAdd, to: today)!
        let oddsRatio = Double(draws.count) / Double(hitRates.totalWins)
        let expectedDays = (oddsRatio - 1) * 3.5
        let expectedDate = cal.date(byAdding: .day, value: Int(expectedDays.rounded()), to: firstPlay)!
        return (bestDay, expectedDate)
    }
}
