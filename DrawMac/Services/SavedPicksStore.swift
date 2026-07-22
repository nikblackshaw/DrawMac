import Foundation

@MainActor
class SavedPicksStore: ObservableObject {
    @Published var picks: [SavedPick] = []

    private var saveURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("saved_picks.json")
    }

    init() {
        load()
    }

    func save(_ pick: SavedPick) {
        picks.append(pick)
        persist()
    }

    func remove(_ pick: SavedPick) {
        picks.removeAll { $0.id == pick.id }
        persist()
    }

    func clearAll() {
        picks = []
        persist()
    }

    func contains(_ numbers: [Int], stars: [Int] = [], bonus: Int? = nil, game: String) -> Bool {
        picks.contains { $0.game == game && $0.numbers == numbers && $0.stars == stars && $0.bonus == bonus }
    }

    private func load() {
        guard let data = try? Data(contentsOf: saveURL),
              let decoded = try? JSONDecoder().decode([SavedPick].self, from: data) else { return }
        picks = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(picks) else { return }
        try? data.write(to: saveURL, options: .atomic)
    }
}
