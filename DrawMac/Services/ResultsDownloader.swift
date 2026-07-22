import Foundation

actor ResultsDownloader {
    enum DownloadError: Error {
        case invalidURL
        case networkError(Error)
        case noData
        case parseError
    }

    private let lottoURL = "https://www.national-lottery.co.uk/results/lotto/draw-history/csv"
    private let euroURL = "https://www.national-lottery.co.uk/results/euromillions/draw-history/csv"

    struct LottoDrawResult {
        let drawNumber: Int
        let date: Date
        let numbers: [Int]
        let bonus: Int
        let jackpot: String
    }

    struct EuroDrawResult {
        let drawNumber: Int
        let date: Date
        let numbers: [Int]
        let stars: [Int]
        let jackpot: String
    }

    func fetchLatestLotto() async throws -> [LottoDrawResult] {
        guard let url = URL(string: lottoURL) else { throw DownloadError.invalidURL }
        let (data, _) = try await URLSession.shared.data(from: url)
        return try parseLottoXML(data)
    }

    func fetchLatestEuro() async throws -> [EuroDrawResult] {
        guard let url = URL(string: euroURL) else { throw DownloadError.invalidURL }
        let (data, _) = try await URLSession.shared.data(from: url)
        return try parseEuroXML(data)
    }

    private func parseLottoXML(_ data: Data) throws -> [LottoDrawResult] {
        let parser = LottoXMLParser(data: data)
        guard parser.parse() else { throw DownloadError.parseError }
        return parser.results
    }

    private func parseEuroXML(_ data: Data) throws -> [EuroDrawResult] {
        let parser = EuroXMLParser(data: data)
        guard parser.parse() else { throw DownloadError.parseError }
        return parser.results
    }

    func saveLottoCSV(_ results: [LottoDrawResult]) throws -> URL {
        let fileManager = FileManager.default
        let appSupport = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let csvURL = appSupport.appendingPathComponent("lotto_history.csv")

        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"

        let df = DateFormatter()
        df.dateFormat = "d MMM yyyy"

        var csv = "Draw_No,Day,DD,MMM,YYYY,N1,N2,N3,N4,N5,N6,BN,Jackpot\n"
        for r in results {
            let comps = Calendar.current.dateComponents([.day, .month, .year], from: r.date)
            let dd = comps.day.map(String.init) ?? ""
            let monthNum = comps.month ?? 1
            let mmm = DateFormatter().shortMonthSymbols[monthNum - 1]
            let yyyy = comps.year.map(String.init) ?? ""
            let day = df.string(from: r.date)
            let nums = r.numbers.sorted().map(String.init).joined(separator: ",")
            csv += "\(r.drawNumber),\(day),\(dd),\(mmm),\(yyyy),\(nums),\(r.bonus),\(r.jackpot)\n"
        }
        try csv.write(to: csvURL, atomically: true, encoding: .utf8)
        return csvURL
    }

    func saveEuroCSV(_ results: [EuroDrawResult]) throws -> URL {
        let fileManager = FileManager.default
        let appSupport = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let csvURL = appSupport.appendingPathComponent("euromillions_history.csv")

        var csv = "date,n1,n2,n3,n4,n5,s1,s2\n"
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        for r in results {
            let dateStr = fmt.string(from: r.date)
            let nums = r.numbers.sorted().map(String.init).joined(separator: ",")
            let stars = r.stars.sorted().map(String.init).joined(separator: ",")
            csv += "\(dateStr),\(nums),\(stars)\n"
        }
        try csv.write(to: csvURL, atomically: true, encoding: .utf8)
        return csvURL
    }

    func mergeAndSaveLottoCSV(existingURL: URL, newResults: [LottoDrawResult]) async throws -> URL {
        let fileManager = FileManager.default
        let appSupport = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let csvURL = appSupport.appendingPathComponent("lotto_history.csv")

        var existingDraws: Set<Int> = []
        var lines: [String] = []

        // Prefer Application Support file over bundle (so previous downloads are included)
        let sourceURL = fileManager.fileExists(atPath: csvURL.path) ? csvURL : existingURL

        if let existingData = try? String(contentsOf: sourceURL, encoding: .utf8) {
            let rows = existingData.components(separatedBy: .newlines)
            if let header = rows.first {
                lines.append(header)
            } else {
                lines.append("Draw_No,Day,DD,MMM,YYYY,N1,N2,N3,N4,N5,N6,BN,Jackpot")
            }
            for row in rows.dropFirst().filter({ !$0.isEmpty }) {
                let cols = row.components(separatedBy: ",")
                if let drawNo = Int(cols[0].trimmingCharacters(in: .whitespacesAndNewlines)) {
                    existingDraws.insert(drawNo)
                    lines.append(row)
                }
            }
        } else {
            lines.append("Draw_No,Day,DD,MMM,YYYY,N1,N2,N3,N4,N5,N6,BN,Jackpot")
        }

        let df = DateFormatter()
        df.dateFormat = "d MMM yyyy"

        for r in newResults {
            guard !existingDraws.contains(r.drawNumber) else { continue }
            let comps = Calendar.current.dateComponents([.day, .month, .year], from: r.date)
            let dd = comps.day.map(String.init) ?? ""
            let monthNum = comps.month ?? 1
            let mmm = DateFormatter().shortMonthSymbols[monthNum - 1]
            let yyyy = comps.year.map(String.init) ?? ""
            let day = df.string(from: r.date)
            let nums = r.numbers.sorted().map(String.init).joined(separator: ",")
            lines.append("\(r.drawNumber),\(day),\(dd),\(mmm),\(yyyy),\(nums),\(r.bonus),\(r.jackpot)")
        }

        try lines.joined(separator: "\n").write(to: csvURL, atomically: true, encoding: .utf8)
        return csvURL
    }

    func mergeAndSaveEuroCSV(existingURL: URL, newResults: [EuroDrawResult]) async throws -> URL {
        let fileManager = FileManager.default
        let appSupport = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let csvURL = appSupport.appendingPathComponent("euromillions_history.csv")

        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"

        var existingDates: Set<String> = []
        var lines: [String] = []

        let sourceURL = fileManager.fileExists(atPath: csvURL.path) ? csvURL : existingURL

        if let existingData = try? String(contentsOf: sourceURL, encoding: .utf8) {
            let rows = existingData.components(separatedBy: .newlines)
            if let header = rows.first {
                lines.append(header)
            } else {
                lines.append("date,n1,n2,n3,n4,n5,s1,s2")
            }
            for row in rows.dropFirst().filter({ !$0.isEmpty }) {
                let cols = row.components(separatedBy: ",")
                if let dateStr = cols.first, !dateStr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    existingDates.insert(dateStr.trimmingCharacters(in: .whitespacesAndNewlines))
                    lines.append(row)
                }
            }
        } else {
            lines.append("date,n1,n2,n3,n4,n5,s1,s2")
        }

        for r in newResults {
            let dateStr = fmt.string(from: r.date)
            guard !existingDates.contains(dateStr) else { continue }
            let nums = r.numbers.sorted().map(String.init).joined(separator: ",")
            let stars = r.stars.sorted().map(String.init).joined(separator: ",")
            lines.append("\(dateStr),\(nums),\(stars)")
        }

        try lines.joined(separator: "\n").write(to: csvURL, atomically: true, encoding: .utf8)
        return csvURL
    }
}

// MARK: - Lotto XML Parser
private class LottoXMLParser: NSObject, XMLParserDelegate {
    let parser: XMLParser
    var results: [ResultsDownloader.LottoDrawResult] = []
    private var currentElement = ""
    private var currentDrawNumber = 0
    private var currentDate = Date()
    private var currentBalls: [Int] = []
    private var currentBonus = 0
    private var currentJackpot = ""

    init(data: Data) {
        self.parser = XMLParser(data: data)
        super.init()
        parser.delegate = self
    }

    func parse() -> Bool {
        return parser.parse()
    }

    // swiftlint:disable:next cyclomatic_complexity
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        currentElement = elementName
        if elementName == "draw" {
            currentDrawNumber = 0
            currentBalls = []
            currentBonus = 0
            currentJackpot = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        switch currentElement {
        case "draw-number":
            currentDrawNumber = Int(trimmed) ?? 0
        case "draw-date":
            let fmt = DateFormatter()
            fmt.dateFormat = "yyyy-MM-dd"
            currentDate = fmt.date(from: trimmed) ?? Date()
        case "ball":
            currentBalls.append(Int(trimmed) ?? 0)
        case "bonus-ball":
            currentBonus = Int(trimmed) ?? 0
        case "jackpot-amount":
            currentJackpot = trimmed
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "game" {
            guard currentBalls.count >= 6 else { return }
            let nums = Array(currentBalls.prefix(6))
            let result = ResultsDownloader.LottoDrawResult(
                drawNumber: currentDrawNumber,
                date: currentDate,
                numbers: nums,
                bonus: currentBonus,
                jackpot: currentJackpot
            )
            results.append(result)
        }
    }
}

// MARK: - EuroMillions XML Parser
private class EuroXMLParser: NSObject, XMLParserDelegate {
    let parser: XMLParser
    var results: [ResultsDownloader.EuroDrawResult] = []
    private var currentElement = ""
    private var currentDrawNumber = 0
    private var currentDate = Date()
    private var currentBalls: [Int] = []
    private var currentStars: [Int] = []
    private var currentJackpot = ""

    init(data: Data) {
        self.parser = XMLParser(data: data)
        super.init()
        parser.delegate = self
    }

    func parse() -> Bool {
        return parser.parse()
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        currentElement = elementName
        if elementName == "draw" {
            currentDrawNumber = 0
            currentBalls = []
            currentStars = []
            currentJackpot = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        switch currentElement {
        case "draw-number":
            currentDrawNumber = Int(trimmed) ?? 0
        case "draw-date":
            let fmt = DateFormatter()
            fmt.dateFormat = "yyyy-MM-dd"
            currentDate = fmt.date(from: trimmed) ?? Date()
        case "ball":
            currentBalls.append(Int(trimmed) ?? 0)
        case "bonus-ball":
            currentStars.append(Int(trimmed) ?? 0)
        case "jackpot-amount":
            currentJackpot = trimmed
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "game" {
            guard currentBalls.count >= 5, currentStars.count >= 2 else { return }
            let result = ResultsDownloader.EuroDrawResult(
                drawNumber: currentDrawNumber,
                date: currentDate,
                numbers: Array(currentBalls.prefix(5)),
                stars: Array(currentStars.prefix(2)),
                jackpot: currentJackpot
            )
            results.append(result)
        }
    }
}
