import Foundation

struct SavedPick: Identifiable, Codable {
    let id: UUID
    let game: String
    let numbers: [Int]
    let stars: [Int]
    let bonus: Int?
    let score: Int?
    let strategy: String?
    let dateSaved: Date

    init(game: String, numbers: [Int], stars: [Int] = [], bonus: Int? = nil, score: Int? = nil, strategy: String? = nil) {
        self.id = UUID()
        self.game = game
        self.numbers = numbers
        self.stars = stars
        self.bonus = bonus
        self.score = score
        self.strategy = strategy
        self.dateSaved = Date()
    }
}
