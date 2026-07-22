import SwiftUI

struct EuroHistoryView: View {
    @EnvironmentObject var store: EuroDataStore
    @State private var searchText = ""
    @State private var sortAscending = false

    private var filteredDraws: [EuroDraw] {
        let sorted = sortAscending ? store.draws.reversed() : store.draws
        if searchText.isEmpty { return sorted }
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return sorted.filter { draw in
            fmt.string(from: draw.date).contains(searchText) ||
            draw.numbers.map(String.init).joined(separator: ", ").contains(searchText) ||
            draw.jackpot.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        Group {
            if store.isLoading {
                ProgressView("Loading draws...")
            } else if store.draws.isEmpty {
                ContentUnavailableView("No Draws", systemImage: "tray", description: Text("Could not load draw history."))
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Text("Total Draws: \(store.draws.count)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        Button {
                            sortAscending.toggle()
                        } label: {
                            Label(sortAscending ? "Oldest first" : "Newest first",
                                  systemImage: sortAscending ? "arrow.up" : "arrow.down")
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 4)

                    List(filteredDraws) { draw in
                        HStack(spacing: 8) {
                            Text(draw.date, style: .date)
                                .font(.caption)
                                .frame(width: 90, alignment: .leading)
                            HStack(spacing: 4) {
                                ForEach(draw.numbers, id: \.self) { n in
                                    BallView(number: n, size: 30, color: .euroBlue)
                                }
                                Text("+")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                ForEach(draw.stars, id: \.self) { s in
                                    EuroStarView(number: s, size: 28)
                                }
                            }
                            Spacer()
                            Text(draw.jackpot)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search draws...")
    }
}
