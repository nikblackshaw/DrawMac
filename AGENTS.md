# DrawMac — Project Guide

## Overview
macOS app for UK Lotto and EuroMillions lottery number generation, frequency analysis, and draw history. Generates "golden predictions" based on historical data analysis.

## Tech Stack
- SwiftUI (macOS)
- Local data persistence
- Network fetching for draw results

## Key Files

### Views
- `Views/ContentView.swift` — Main tab view (Lotto/EuroMillions/Saved/Learned)
- `Views/LottoView.swift` — Lotto number display
- `Views/EuroView.swift` — EuroMillions number display
- `Views/LottoGeneratorView.swift` — Generate Lotto numbers (auto-saves top 10 to tracked)
- `Views/EuroGeneratorView.swift` — Generate EuroMillions numbers (auto-saves top 10 to tracked)
- `Views/LottoFrequencyView.swift` — Lotto number frequency analysis
- `Views/EuroFrequencyView.swift` — EuroMillions frequency analysis
- `Views/LottoHistoryView.swift` — Lotto draw history
- `Views/EuroHistoryView.swift` — EuroMillions draw history
- `Views/GoldenPredictionsView.swift` — Lotto golden predictions (auto-saves to tracked)
- `Views/EuroGoldenPredictionsView.swift` — EuroMillions golden predictions (auto-saves to tracked)
- `Views/SavedPicksView.swift` — Saved picks from generators
- `Views/LearnedExperienceView.swift` — Learned experience generator (uses learning data)
- `Views/AnalysisView.swift` — Tracked picks analysis (overall, frequency, strategy, numbers)
- `Views/BallView.swift` — Lottery ball display component

### Services
- `Services/ResultsDownloader.swift` — Fetch latest draw results (auto-compares tracked picks)
- `Services/LottoDataStore.swift` — Lotto data persistence
- `Services/EuroDataStore.swift` — EuroMillions data persistence
- `Services/SavedPicksStore.swift` — Saved picks persistence
- `Services/TrackedPicksStore.swift` — Auto-tracking, comparison, learning data, learned generation

### Models
- `Models/LottoDraw.swift` — Lotto draw model
- `Models/EuroDraw.swift` — EuroMillions draw model
- `Models/SavedPick.swift` — Saved pick model
- `Models/TrackedPick.swift` — Tracked prediction model + LearningData

## Conventions
- macOS-only (not iOS)
- Uses `project.yml` for project generation (XcodeGen)
- Network calls for fetching draw results
- Local caching of historical data
- Frequency analysis based on historical draws

## Build
- XcodeGen project (`project.yml`)
- Run `xcodegen generate` to create/update Xcode project
- macOS deployment target

## Testing
- Unit tests in `DrawMacTests/`
- Run: `xcodebuild -scheme DrawMac test`
