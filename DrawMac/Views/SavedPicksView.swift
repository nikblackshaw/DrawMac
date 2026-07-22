import SwiftUI

struct SavedPicksView: View {
    @ObservedObject var savedStore: SavedPicksStore
    @State private var selectedGame: String = "All"

    private var games: [String] {
        var set = Set(savedStore.picks.map { $0.game })
        set.insert("All")
        return Array(set).sorted()
    }

    private var filteredPicks: [SavedPick] {
        if selectedGame == "All" {
            return savedStore.picks
        }
        return savedStore.picks.filter { $0.game == selectedGame }
    }

    var body: some View {
        VStack(spacing: 0) {
            if savedStore.picks.isEmpty {
                Spacer()
                ContentUnavailableView(
                    "No Saved Picks",
                    systemImage: "star",
                    description: Text("Star any generated numbers to save them here.")
                )
                Spacer()
            } else {
                Picker("Game", selection: $selectedGame) {
                    ForEach(games, id: \.self) { game in
                        Text(game).tag(game)
                    }
                }
                .pickerStyle(.segmented)
                .padding()

                List {
                    ForEach(filteredPicks) { pick in
                        SavedPickCard(pick: pick) {
                            savedStore.remove(pick)
                        }
                    }
                }
            }
        }
    }
}

struct SavedPickCard: View {
    let pick: SavedPick
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(pick.game)
                    .font(.headline)
                Spacer()
                Text(pick.dateSaved, style: .date)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 4) {
                ForEach(pick.numbers, id: \.self) { n in
                    BallView(number: n, size: 32, color: pick.game == "EuroMillions" ? .euroBlue : .lottoRed)
                }
                if let bonus = pick.bonus {
                    Text("+")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    BallView(number: bonus, size: 28, color: .teal)
                }
                if !pick.stars.isEmpty {
                    Text("+")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    ForEach(pick.stars, id: \.self) { s in
                        EuroStarView(number: s, size: 28)
                    }
                }
                Spacer()
            }

            HStack {
                if let strategy = pick.strategy {
                    Label(strategy, systemImage: "wand.and.stars")
                }
                if let score = pick.score {
                    Label("Score: \(score)", systemImage: "chart.bar")
                }
                Spacer()
                Text(pick.dateSaved, style: .time)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
