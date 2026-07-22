import Foundation

struct TrackedPick: Identifiable, Codable {
    let id: UUID
    let game: String
    let generatorType: String
    let numbers: [Int]
    let stars: [Int]
    let bonus: Int?
    let score: Int?
    let dateSaved: Date
    var matchedNumbers: [Int]?
    var matchedStars: [Int]?
    var matchCount: Int?
    var bonusMatched: Bool?
    var drawDate: Date?
    var prizeTier: String?

    init(game: String, generatorType: String, numbers: [Int], stars: [Int] = [], bonus: Int? = nil, score: Int? = nil) {
        self.id = UUID()
        self.game = game
        self.generatorType = generatorType
        self.numbers = numbers
        self.stars = stars
        self.bonus = bonus
        self.score = score
        self.dateSaved = Date()
    }
}

struct LearningData: Codable {
    var numberPerformance: [Int: Int]
    var rangePerformance: [String: Int]
    var strategyPerformance: [String: Int]
    var totalDraws: Int

    init() {
        self.numberPerformance = [:]
        self.rangePerformance = [:]
        self.strategyPerformance = [:]
        self.totalDraws = 0
    }
}
