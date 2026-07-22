import Foundation

struct EuroGoldenPattern: Identifiable {
    let id = UUID()
    let type: String
    let numbers: [Int]
    let stars: [Int]
    let date: Date?
    let details: String
}

struct EuroGoldenLine: Identifiable {
    let id = UUID()
    let numbers: [Int]
    let stars: [Int]
    let score: Double
    let fibonacciCount: Int
    let goldenPairs: [(Int, Int, Double)]
    let oddCount: Int
    let lowCount: Int
}

@MainActor
class EuroDataStore: ObservableObject {
    @Published var draws: [EuroDraw] = []
    @Published var stats: EuroDrawStats?
    @Published var isLoading = false
    @Published var goldenPatterns: [EuroGoldenPattern] = []
    @Published var goldenPredictions: [EuroGoldenLine] = []
    @Published var numberScores: [Int: Double] = [:]

    private let PHI = 1.618033988749895
    private let FIB = [1, 2, 3, 5, 8, 13, 21, 34]
    private let PRIMES = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47]
    private var allSeen: Set<String> = []
    private var accumulated: [EuroGeneratedLine] = []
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
            let appSupportURL = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("euromillions_history.csv")
            if let appSupportURL, FileManager.default.fileExists(atPath: appSupportURL.path) {
                url = appSupportURL
            } else if let bundleURL = Bundle.main.url(forResource: "euromillions_history", withExtension: "csv") {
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

    private func parseCSV(_ data: String) -> [EuroDraw] {
        var results: [EuroDraw] = []
        let cleaned = data.replacingOccurrences(of: "\r", with: "")
        let rows = cleaned.components(separatedBy: "\n").dropFirst()
        for row in rows where !row.isEmpty {
            let cols = row.components(separatedBy: ",")
            guard cols.count >= 8 else { continue }
            let dateStr = cols[0].trimmingCharacters(in: .whitespaces)
            let nums = cols[1...5].compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            let stars = cols[6...7].compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            let jackpot = cols.count > 8 ? cols[8].trimmingCharacters(in: .whitespaces) : ""
            if nums.count == 5 && stars.count == 2 {
                results.append(EuroDraw(dateString: dateStr, numbers: nums.sorted(), stars: stars.sorted(), jackpot: jackpot))
            }
        }
        return results
    }

    private func computeStats() {
        var numFreq: [Int: Int] = [:]
        var starFreq: [Int: Int] = [:]
        for draw in draws {
            for num in draw.numbers {
                numFreq[num, default: 0] += 1
            }
            for star in draw.stars {
                starFreq[star, default: 0] += 1
            }
        }
        let sortedNums = numFreq.sorted { $0.key < $1.key }
        let mostFreqNums = sortedNums.sorted { $0.value > $1.value }.prefix(10).map { ($0.key, $0.value) }
        let leastFreqNums = sortedNums.sorted { $0.value < $1.value }.prefix(10).map { ($0.key, $0.value) }
        let mostFreqStars = starFreq.sorted { $0.value > $1.value }.prefix(10).map { ($0.key, $0.value) }

        stats = EuroDrawStats(
            numberFrequencies: numFreq,
            starFrequencies: starFreq,
            totalDraws: draws.count,
            mostFrequentNumbers: Array(mostFreqNums),
            leastFrequentNumbers: Array(leastFreqNums),
            mostFrequentStars: Array(mostFreqStars)
        )
        computeEuroGoldenAnalysis()
    }

    func generateLines(count: Int = 10) -> [EuroGeneratedLine] {
        guard let stats = stats else { return [] }
        let lines = (0..<count).map { _ in
            let (numbers, stars) = generateOneLine(stats: stats)
            let patternScore = calculatePatternScore(numbers)
            let rates = computeHitRates(numbers: numbers, stars: stars)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDate(numbers: numbers, stars: stars, hitRates: rates)
            return EuroGeneratedLine(numbers: numbers, stars: stars, patternScore: patternScore, hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
        }.sorted { $0.patternScore > $1.patternScore }
        accumulate(lines)
        return lines
    }

    private func keyFor(line: EuroGeneratedLine) -> String {
        let nums = line.numbers.map(String.init).joined(separator: "-")
        let sts = line.stars.map(String.init).joined(separator: "-")
        return "\(nums)|\(sts)"
    }

    private func accumulate(_ newLines: [EuroGeneratedLine]) {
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

    private func bestFromAccumulated(count: Int, sortBy: (EuroGeneratedLine, EuroGeneratedLine) -> Bool) -> [EuroGeneratedLine] {
        let sorted = accumulated.sorted(by: sortBy)
        return Array(sorted.prefix(count))
    }

    private func oddsScore(for rates: EuroHitRates) -> Int {
        let ratio = rates.totalWins > 0 ? Double(rates.totalDraws) / Double(rates.totalWins) : 999
        return max(0, Int(100 - ratio * 0.5))
    }

    nonisolated func generateBestOdds(stats: EuroDrawStats?, draws: [EuroDraw], count: Int = 10, maxAttempts: Int = 2000) -> [EuroGeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [EuroGeneratedLine] = []
        var seen: Set<String> = []
        for _ in 0..<maxAttempts {
            let (numbers, stars) = generateOneLineNonisolated(stats: stats)
            let rates = computeHitRatesNonisolated(numbers: numbers, stars: stars, draws: draws)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDateNonisolated(numbers: numbers, stars: stars, hitRates: rates, draws: draws)
            let line = EuroGeneratedLine(numbers: numbers, stars: stars, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = "\(line.numbers.map(String.init).joined(separator: "-"))|\(line.stars.map(String.init).joined(separator: "-"))"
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

    nonisolated func generateBestScore(stats: EuroDrawStats?, draws: [EuroDraw], count: Int = 10, maxAttempts: Int = 2000) -> [EuroGeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [EuroGeneratedLine] = []
        var seen: Set<String> = []
        for _ in 0..<maxAttempts {
            let (numbers, stars) = generateOneLineNonisolated(stats: stats)
            let rates = computeHitRatesNonisolated(numbers: numbers, stars: stars, draws: draws)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDateNonisolated(numbers: numbers, stars: stars, hitRates: rates, draws: draws)
            let line = EuroGeneratedLine(numbers: numbers, stars: stars, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = "\(line.numbers.map(String.init).joined(separator: "-"))|\(line.stars.map(String.init).joined(separator: "-"))"
            if seen.contains(k) { continue }
            seen.insert(k)
            newLines.append(line)
        }
        return newLines.sorted { $0.patternScore > $1.patternScore }.prefix(count).map { $0 }
    }

    nonisolated func generateBestCombined(stats: EuroDrawStats?, draws: [EuroDraw], count: Int = 10, maxAttempts: Int = 2000) -> [EuroGeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [EuroGeneratedLine] = []
        var seen: Set<String> = []
        for _ in 0..<maxAttempts {
            let (numbers, stars) = generateOneLineNonisolated(stats: stats)
            let rates = computeHitRatesNonisolated(numbers: numbers, stars: stars, draws: draws)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDateNonisolated(numbers: numbers, stars: stars, hitRates: rates, draws: draws)
            let line = EuroGeneratedLine(numbers: numbers, stars: stars, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = "\(line.numbers.map(String.init).joined(separator: "-"))|\(line.stars.map(String.init).joined(separator: "-"))"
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

    nonisolated func generateLines(stats: EuroDrawStats?, draws: [EuroDraw], count: Int = 10) -> [EuroGeneratedLine] {
        guard let stats = stats else { return [] }
        return (0..<count).map { _ in
            let (numbers, stars) = generateOneLineNonisolated(stats: stats)
            let patternScore = calculatePatternScore(numbers)
            let rates = computeHitRatesNonisolated(numbers: numbers, stars: stars, draws: draws)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDateNonisolated(numbers: numbers, stars: stars, hitRates: rates, draws: draws)
            return EuroGeneratedLine(numbers: numbers, stars: stars, patternScore: patternScore, hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
        }.sorted { $0.patternScore > $1.patternScore }
    }

    nonisolated private func generateOneLineNonisolated(stats: EuroDrawStats) -> ([Int], [Int]) {
        var weightedPool: [Int] = []
        for num in 1...50 {
            let freq = stats.numberFrequencies[num] ?? 0
            weightedPool.append(contentsOf: Array(repeating: num, count: max(1, freq)))
        }
        var selectedNums: Set<Int> = []
        while selectedNums.count < 5 {
            selectedNums.insert(weightedPool.randomElement() ?? Int.random(in: 1...50))
        }
        var weightedStars: [Int] = []
        for num in 1...12 {
            let freq = stats.starFrequencies[num] ?? 0
            weightedStars.append(contentsOf: Array(repeating: num, count: max(1, freq)))
        }
        var selectedStars: Set<Int> = []
        while selectedStars.count < 2 {
            selectedStars.insert(weightedStars.randomElement() ?? Int.random(in: 1...12))
        }
        return (selectedNums.sorted(), selectedStars.sorted())
    }

    nonisolated private func computeHitRatesNonisolated(numbers: [Int], stars: [Int], draws: [EuroDraw]) -> EuroHitRates {
        let numsSet = Set(numbers)
        let starsSet = Set(stars)
        var wins = 0, m3 = 0, m4 = 0, m5 = 0
        for draw in draws {
            let drawNumsSet = Set(draw.numbers)
            let drawStarsSet = Set(draw.stars)
            let mainMatch = numsSet.intersection(drawNumsSet).count
            let starMatch = starsSet.intersection(drawStarsSet).count
            switch mainMatch {
            case 5: m5 += 1; wins += 1
            case 4: m4 += 1; wins += 1
            case 3: m3 += 1; wins += 1
            case 2: if starMatch >= 1 { wins += 1 }
            case 1: if starMatch == 2 { wins += 1 }
            default: break
            }
        }
        return EuroHitRates(totalWins: wins, matched3Main: m3, matched4Main: m4, matched5Main: m5, totalDraws: draws.count)
    }

    nonisolated private func computeBestDayAndExpectedDateNonisolated(numbers: [Int], stars: [Int], hitRates: EuroHitRates, draws: [EuroDraw]) -> (String?, Date?) {
        guard hitRates.totalWins > 0 else { return (nil, nil) }
        let numsSet = Set(numbers)
        let starsSet = Set(stars)
        var tueWins = 0, friWins = 0
        let cal = Calendar.current
        for draw in draws {
            let drawNumsSet = Set(draw.numbers)
            let drawStarsSet = Set(draw.stars)
            let mainMatch = numsSet.intersection(drawNumsSet).count
            let starMatch = starsSet.intersection(drawStarsSet).count
            var isWin = false
            switch mainMatch {
            case 5, 4, 3: isWin = true
            case 2: isWin = starMatch >= 1
            case 1: isWin = starMatch == 2
            default: break
            }
            guard isWin else { continue }
            let weekday = cal.component(.weekday, from: draw.date)
            if weekday == 3 { tueWins += 1 } else if weekday == 6 { friWins += 1 }
        }
        let bestDay = tueWins >= friWins ? "Tue" : "Fri"
        let bestWeekday = bestDay == "Tue" ? 3 : 6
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

    nonisolated private func calculatePatternScore(_ numbers: [Int]) -> Int {
        var score = 0
        let oddCount = numbers.filter { $0 % 2 == 1 }.count
        score += max(0, 25 - abs(2 - oddCount) * 8)
        let lowCount = numbers.filter { $0 <= 25 }.count
        score += max(0, 25 - abs(2 - lowCount) * 8)
        let sum = numbers.reduce(0, +)
        if (100...150).contains(sum) { score += 20 } else if (70...180).contains(sum) { score += 10 }
        var consecutive = 0
        for i in 0..<numbers.count - 1 {
            if numbers[i + 1] - numbers[i] == 1 { consecutive += 1 }
        }
        score += max(0, 15 - consecutive * 8)
        let spread = numbers.last! - numbers.first!
        if spread >= 35 { score += 15 } else if spread >= 25 { score += 10 } else if spread >= 15 { score += 5 }
        return min(100, score)
    }

    func generateBestOdds(count: Int = 10, maxAttempts: Int = 2000) -> [EuroGeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [EuroGeneratedLine] = []
        for _ in 0..<maxAttempts {
            let (numbers, stars) = generateOneLine(stats: stats)
            let rates = computeHitRates(numbers: numbers, stars: stars)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDate(numbers: numbers, stars: stars, hitRates: rates)
            let line = EuroGeneratedLine(numbers: numbers, stars: stars, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = keyFor(line: line)
            if allSeen.contains(k) { continue }
            newLines.append(line)
        }
        accumulate(newLines)
        return bestFromAccumulated(count: count) { oddsScore(for: $0.hitRates) > oddsScore(for: $1.hitRates) }
    }

    func generateBestScore(count: Int = 10, maxAttempts: Int = 2000) -> [EuroGeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [EuroGeneratedLine] = []
        for _ in 0..<maxAttempts {
            let (numbers, stars) = generateOneLine(stats: stats)
            let rates = computeHitRates(numbers: numbers, stars: stars)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDate(numbers: numbers, stars: stars, hitRates: rates)
            let line = EuroGeneratedLine(numbers: numbers, stars: stars, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = keyFor(line: line)
            if allSeen.contains(k) { continue }
            newLines.append(line)
        }
        accumulate(newLines)
        return bestFromAccumulated(count: count) { $0.patternScore > $1.patternScore }
    }

    func generateBestCombined(count: Int = 10, maxAttempts: Int = 2000) -> [EuroGeneratedLine] {
        guard let stats = stats else { return [] }
        var newLines: [EuroGeneratedLine] = []
        for _ in 0..<maxAttempts {
            let (numbers, stars) = generateOneLine(stats: stats)
            let rates = computeHitRates(numbers: numbers, stars: stars)
            let (bestDay, expectedDate) = computeBestDayAndExpectedDate(numbers: numbers, stars: stars, hitRates: rates)
            let line = EuroGeneratedLine(numbers: numbers, stars: stars, patternScore: calculatePatternScore(numbers), hitRates: rates, bestDay: bestDay, expectedDate: expectedDate)
            let k = keyFor(line: line)
            if allSeen.contains(k) { continue }
            newLines.append(line)
        }
        accumulate(newLines)
        return bestFromAccumulated(count: count) {
            ($0.patternScore + oddsScore(for: $0.hitRates)) > ($1.patternScore + oddsScore(for: $1.hitRates))
        }
    }

    private func computeHitRates(numbers: [Int], stars: [Int]) -> EuroHitRates {
        let numsSet = Set(numbers)
        let starsSet = Set(stars)
        var wins = 0
        var m3 = 0, m4 = 0, m5 = 0

        for draw in draws {
            let drawNumsSet = Set(draw.numbers)
            let drawStarsSet = Set(draw.stars)
            let mainMatch = numsSet.intersection(drawNumsSet).count
            let starMatch = starsSet.intersection(drawStarsSet).count

            switch mainMatch {
            case 5: m5 += 1; wins += 1
            case 4: m4 += 1; wins += 1
            case 3: m3 += 1; wins += 1
            case 2: if starMatch >= 1 { wins += 1 }
            case 1: if starMatch == 2 { wins += 1 }
            default: break
            }
        }

        return EuroHitRates(
            totalWins: wins,
            matched3Main: m3,
            matched4Main: m4,
            matched5Main: m5,
            totalDraws: draws.count
        )
    }

    private func generateOneLine(stats: EuroDrawStats) -> ([Int], [Int]) {
        var weightedPool: [Int] = []
        for num in 1...50 {
            let freq = stats.numberFrequencies[num] ?? 0
            weightedPool.append(contentsOf: Array(repeating: num, count: max(1, freq)))
        }

        var selectedNums: Set<Int> = []
        while selectedNums.count < 5 {
            selectedNums.insert(weightedPool.randomElement() ?? Int.random(in: 1...50))
        }

        var weightedStars: [Int] = []
        for num in 1...12 {
            let freq = stats.starFrequencies[num] ?? 0
            weightedStars.append(contentsOf: Array(repeating: num, count: max(1, freq)))
        }

        var selectedStars: Set<Int> = []
        while selectedStars.count < 2 {
            selectedStars.insert(weightedStars.randomElement() ?? Int.random(in: 1...12))
        }

        return (selectedNums.sorted(), selectedStars.sorted())
    }


    private func computeBestDayAndExpectedDate(numbers: [Int], stars: [Int], hitRates: EuroHitRates) -> (String?, Date?) {
        guard hitRates.totalWins > 0 else { return (nil, nil) }
        let numsSet = Set(numbers)
        let starsSet = Set(stars)
        var tueWins = 0
        var friWins = 0
        let cal = Calendar.current

        for draw in draws {
            let drawNumsSet = Set(draw.numbers)
            let drawStarsSet = Set(draw.stars)
            let mainMatch = numsSet.intersection(drawNumsSet).count
            let starMatch = starsSet.intersection(drawStarsSet).count

            var isWin = false
            switch mainMatch {
            case 5, 4, 3: isWin = true
            case 2: isWin = starMatch >= 1
            case 1: isWin = starMatch == 2
            default: break
            }
            guard isWin else { continue }

            let weekday = cal.component(.weekday, from: draw.date)
            if weekday == 3 { tueWins += 1 }
            else if weekday == 6 { friWins += 1 }
        }

        let bestDay = tueWins >= friWins ? "Tue" : "Fri"
        let bestWeekday = bestDay == "Tue" ? 3 : 6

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

    // MARK: - Golden Analysis

    func computeEuroGoldenAnalysis() {
        let alpha = 1.0
        var counts: [Int: Int] = [:]
        for draw in draws {
            for n in draw.numbers {
                counts[n, default: 0] += 1
            }
        }
        let totalObserved = counts.values.reduce(0, +)

        var scores: [Int: Double] = [:]
        for n in 1...50 {
            let c = counts[n] ?? 0
            let bayesian = (Double(c) + alpha) / (Double(totalObserved) + 50 * alpha)

            let fibScore = FIB.contains(n) ? 0.8 : (isEuroGoldenRatioWithFib(n) ? 0.5 : 0.2)
            let spiralScore = computeEuroSpiralScore(for: n)
            let rectScore = computeEuroRectangleScore(for: n)
            let ntScore = computeEuroNumberTheoryScore(for: n)

            let recentDraws = Array(draws.suffix(50))
            let recentCount = recentDraws.filter { $0.numbers.contains(n) }.count
            let recencyScore = Double(recentCount) * 0.1

            scores[n] = bayesian * 30 + fibScore * 20 + spiralScore * 15 + rectScore * 15 + ntScore * 10 + recencyScore * 10
        }
        numberScores = scores

        goldenPatterns = []
        findEuroFibonacciPairs()
        findEuroGoldenRatioPairs()
        findEuroGoldenRectangles()
    }

    private func isEuroGoldenRatioWithFib(_ n: Int) -> Bool {
        for f in FIB {
            let ratio = Double(max(n, f)) / Double(min(n, f))
            if abs(ratio - PHI) < 0.1 { return true }
        }
        return false
    }

    private func computeEuroSpiralScore(for n: Int) -> Double {
        var score = 0.0
        let goldenAngle = 137.508
        for startN in stride(from: 5, through: 45, by: 5) {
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

    private func computeEuroRectangleScore(for n: Int) -> Double {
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

    private func computeEuroNumberTheoryScore(for n: Int) -> Double {
        var score = 0.1
        if PRIMES.contains(n) { score += 0.3 }
        let divisors = (1...n).filter { n % $0 == 0 }.count
        if divisors >= 4 { score += 0.2 }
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

    private func findEuroFibonacciPairs() {
        for draw in draws.suffix(100) {
            let fibNums = draw.numbers.filter { FIB.contains($0) }
            if fibNums.count >= 2 {
                for i in 0..<fibNums.count {
                    for j in (i+1)..<fibNums.count {
                        goldenPatterns.append(EuroGoldenPattern(
                            type: "Fibonacci Pair",
                            numbers: [fibNums[i], fibNums[j]],
                            stars: draw.stars,
                            date: draw.date,
                            details: "Both Fibonacci numbers"
                        ))
                        if goldenPatterns.count >= 30 { return }
                    }
                }
            }
        }
    }

    private func findEuroGoldenRatioPairs() {
        for draw in draws.suffix(100) {
            for i in 0..<draw.numbers.count {
                for j in (i+1)..<draw.numbers.count {
                    let n1 = draw.numbers[i]
                    let n2 = draw.numbers[j]
                    let ratio = Double(max(n1, n2)) / Double(min(n1, n2))
                    if abs(ratio - PHI) < 0.15 {
                        goldenPatterns.append(EuroGoldenPattern(
                            type: "Golden Ratio Pair",
                            numbers: [n1, n2],
                            stars: draw.stars,
                            date: draw.date,
                            details: String(format: "Ratio: %.3f (φ=%.4f)", ratio, PHI)
                        ))
                        if goldenPatterns.count >= 60 { return }
                    }
                }
            }
        }
    }

    private func findEuroGoldenRectangles() {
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
                                    goldenPatterns.append(EuroGoldenPattern(
                                        type: "Golden Rectangle",
                                        numbers: [commonArr[k], commonArr[l]],
                                        stars: draws[i].stars,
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

    func generateEuroGoldenPredictions(count: Int = 10) -> [EuroGoldenLine] {
        guard !numberScores.isEmpty else { return [] }

        var lines: [EuroGoldenLine] = []
        var attempts = 0

        while lines.count < count && attempts < 10000 {
            attempts += 1
            let (line, starLine) = generateEuroWeightedLine()
            if validateEuroLine(line) {
                let score = numberScores.filter { line.contains($0.key) }.values.reduce(0, +)
                let fibCount = line.filter { FIB.contains($0) }.count
                let goldenPairs = findEuroGoldenPairsInLine(line)
                let oddCount = line.filter { $0 % 2 == 1 }.count
                let lowCount = line.filter { $0 <= 25 }.count

                lines.append(EuroGoldenLine(
                    numbers: line,
                    stars: starLine,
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

    func generateEuroGoldenLinesBatch(count: Int = 20) -> [EuroGoldenLine] {
        guard !numberScores.isEmpty else { return [] }

        var lines: [EuroGoldenLine] = []
        var attempts = 0

        while lines.count < count && attempts < 10000 {
            attempts += 1
            let (line, starLine) = generateEuroWeightedLine()
            if validateEuroLine(line) {
                let score = numberScores.filter { line.contains($0.key) }.values.reduce(0, +)
                let fibCount = line.filter { FIB.contains($0) }.count
                let goldenPairs = findEuroGoldenPairsInLine(line)
                let oddCount = line.filter { $0 % 2 == 1 }.count
                let lowCount = line.filter { $0 <= 25 }.count

                lines.append(EuroGoldenLine(
                    numbers: line,
                    stars: starLine,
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

    private func generateEuroWeightedLine() -> (numbers: [Int], stars: [Int]) {
        let numbers = Array(1...50)
        let weights = numbers.map { numberScores[$0] ?? 1.0 }
        let totalWeight = weights.reduce(0, +)
        let probabilities = weights.map { $0 / totalWeight }

        var selected: Set<Int> = []
        while selected.count < 5 {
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
        var selectedStars: Set<Int> = []
        while selectedStars.count < 2 {
            selectedStars.insert(Int.random(in: 1...12))
        }
        return (selected.sorted(), selectedStars.sorted())
    }

    private func validateEuroLine(_ line: [Int]) -> Bool {
        let oddCount = line.filter { $0 % 2 == 1 }.count
        guard oddCount >= 1 && oddCount <= 4 else { return false }

        let lowCount = line.filter { $0 <= 25 }.count
        guard lowCount >= 1 && lowCount <= 4 else { return false }

        let fibCount = line.filter { FIB.contains($0) }.count
        guard fibCount >= 1 else { return false }

        let hasGoldenPair = findEuroGoldenPairsInLine(line).count > 0
        guard hasGoldenPair else { return false }

        return true
    }

    private func findEuroGoldenPairsInLine(_ line: [Int]) -> [(Int, Int, Double)] {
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
}
