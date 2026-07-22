import Foundation

struct LottoDraw: Identifiable, Codable, Hashable {
    var id = UUID()
    let date: Date
    let numbers: [Int]
    let bonus: Int
    let jackpot: String

    init(dateString: String, numbers: [Int], bonus: Int, jackpot: String) {
        let fmt = DateFormatter()
        fmt.dateFormat = "d MMM yyyy"
        self.date = fmt.date(from: dateString) ?? Date()
        self.numbers = numbers
        self.bonus = bonus
        self.jackpot = jackpot
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: LottoDraw, rhs: LottoDraw) -> Bool {
        lhs.id == rhs.id
    }
}

struct HitRates: Codable {
    let totalWins: Int
    let matched3: Int
    let matched4: Int
    let matched5: Int
    let matched5Bonus: Int
    let matched6: Int
    let totalDraws: Int
}

struct GeneratedLine: Identifiable, Codable {
    let id = UUID()
    let numbers: [Int]
    let bonus: Int
    let patternScore: Int
    let hitRates: HitRates
    let bestDay: String?
    let expectedDate: Date?
}

struct DrawStats {
    let numberFrequencies: [Int: Int]
    let totalDraws: Int
    let mostFrequentNumbers: [(number: Int, count: Int)]
    let leastFrequentNumbers: [(number: Int, count: Int)]
}
