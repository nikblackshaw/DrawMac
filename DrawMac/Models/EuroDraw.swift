import Foundation

struct EuroDraw: Identifiable, Codable, Hashable {
    var id = UUID()
    let date: Date
    let numbers: [Int]
    let stars: [Int]
    let jackpot: String

    init(dateString: String, numbers: [Int], stars: [Int], jackpot: String) {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        self.date = fmt.date(from: dateString) ?? Date()
        self.numbers = numbers
        self.stars = stars
        self.jackpot = jackpot
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: EuroDraw, rhs: EuroDraw) -> Bool {
        lhs.id == rhs.id
    }
}

struct EuroHitRates: Codable {
    let totalWins: Int
    let matched3Main: Int
    let matched4Main: Int
    let matched5Main: Int
    let totalDraws: Int
}

struct EuroGeneratedLine: Identifiable, Codable {
    let id = UUID()
    let numbers: [Int]
    let stars: [Int]
    let patternScore: Int
    let hitRates: EuroHitRates
    let bestDay: String?
    let expectedDate: Date?
}

struct EuroDrawStats {
    let numberFrequencies: [Int: Int]
    let starFrequencies: [Int: Int]
    let totalDraws: Int
    let mostFrequentNumbers: [(number: Int, count: Int)]
    let leastFrequentNumbers: [(number: Int, count: Int)]
    let mostFrequentStars: [(number: Int, count: Int)]
}
