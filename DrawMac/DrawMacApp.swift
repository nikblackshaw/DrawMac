import SwiftUI

@main
struct DrawMacApp: App {
    @StateObject private var lottoStore = LottoDataStore()
    @StateObject private var euroStore = EuroDataStore()
    @StateObject private var savedStore = SavedPicksStore()
    @StateObject private var trackedStore = TrackedPicksStore()
    private let downloader = ResultsDownloader()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(lottoStore)
                .environmentObject(euroStore)
                .environmentObject(savedStore)
                .environmentObject(trackedStore)
                .frame(minWidth: 700, minHeight: 500)
        }
        .commands {
            CommandMenu("Downloads") {
                Button("Download Latest Lotto Results") {
                    Task {
                        do {
                            let results = try await downloader.fetchLatestLotto()
                            if let existingURL = Bundle.main.url(forResource: "lotto_history", withExtension: "csv") {
                                _ = try await downloader.mergeAndSaveLottoCSV(existingURL: existingURL, newResults: results)
                                await MainActor.run { 
                                    lottoStore.loadCSV()
                                    trackedStore.compareLottoPicks(draws: lottoStore.draws)
                                }
                            }
                        } catch {
                            print("Download failed: \(error)")
                        }
                    }
                }
                .keyboardShortcut("l", modifiers: [.command, .option])

                Button("Download Latest EuroMillions Results") {
                    Task {
                        do {
                            let results = try await downloader.fetchLatestEuro()
                            if let existingURL = Bundle.main.url(forResource: "euromillions_history", withExtension: "csv") {
                                _ = try await downloader.mergeAndSaveEuroCSV(existingURL: existingURL, newResults: results)
                                await MainActor.run { 
                                    euroStore.loadCSV()
                                    trackedStore.compareEuroPicks(draws: euroStore.draws)
                                }
                            }
                        } catch {
                            print("Download failed: \(error)")
                        }
                    }
                }
                .keyboardShortcut("e", modifiers: [.command, .option])
            }
        }
    }
}
