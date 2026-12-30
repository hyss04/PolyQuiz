//
//  MonthlyRecap.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  "Your December": a summary of one month of games, compared with the month before.
//  Pure logic (no Firebase), so it is easy to test. Shown on the Profile card and the recap screen.
//

import Foundation

/// The numbers of one month, worked out from the saved games.
struct MonthlyRecap: Equatable {
    /// The first moment of the month.
    let month: Date
    let games: Int
    let rankedGames: Int
    let wins: Int
    let questions: Int
    let correct: Int
    /// Days in the month with at least one game.
    let activeDays: Int
    /// Most days in a row played inside this month.
    let longestRun: Int
    /// The category with the best accuracy (at least 2 games in it; ties go to the one played more).
    let bestCategory: String?
    let mostPlayed: String?
    /// The best single game (highest accuracy, then the most questions, then the newest).
    let bestGame: GameResult?
    /// The month before, for the comparison.
    let previousGames: Int
    let previousAccuracy: Double?

    /// The month's games, newest first.
    let results: [GameResult]

    // MARK: Building

    static func make(for month: Date, results all: [GameResult], calendar: Calendar = .current) -> MonthlyRecap {
        let start = calendar.dateInterval(of: .month, for: month)?.start ?? month
        let results = all.filter { calendar.isDate($0.playedAt, equalTo: start, toGranularity: .month) }
            .sorted { $0.playedAt > $1.playedAt }
        let previousStart = calendar.date(byAdding: .month, value: -1, to: start) ?? start
        let previous = all.filter { calendar.isDate($0.playedAt, equalTo: previousStart, toGranularity: .month) }

        let ranked = results.filter { $0.place != nil }
        let days = Set(results.map { calendar.startOfDay(for: $0.playedAt) })

        return MonthlyRecap(
            month: start,
            games: results.count,
            rankedGames: ranked.count,
            wins: ranked.filter(\.isWin).count,
            questions: results.reduce(0) { $0 + $1.total },
            correct: results.reduce(0) { $0 + $1.score },
            activeDays: days.count,
            longestRun: longestRun(in: days, calendar: calendar),
            bestCategory: bestCategory(in: results),
            mostPlayed: mostPlayed(in: results),
            bestGame: results.filter { $0.total > 0 }.max { lhs, rhs in
                (lhs.accuracy, lhs.total, lhs.playedAt) < (rhs.accuracy, rhs.total, rhs.playedAt)
            },
            previousGames: previous.count,
            previousAccuracy: accuracy(of: previous),
            results: results)
    }

    /// Months that have games, newest first. The current month is always included so the
    /// recap can say "no games yet this month".
    static func months(with results: [GameResult], now: Date = .now, calendar: Calendar = .current) -> [Date] {
        var starts = Set(results.compactMap { calendar.dateInterval(of: .month, for: $0.playedAt)?.start })
        if let current = calendar.dateInterval(of: .month, for: now)?.start { starts.insert(current) }
        return starts.sorted(by: >)
    }

    // MARK: Text for the screens

    var accuracy: Double? { questions > 0 ? Double(correct) / Double(questions) : nil }

    var accuracyText: String { accuracy.map { "\(Int(($0 * 100).rounded()))%" } ?? "–" }

    var winRateText: String {
        rankedGames > 0 ? "\(Int((Double(wins) / Double(rankedGames) * 100).rounded()))%" : "–"
    }

    /// "December" for this year, "December 2025" for an older year.
    func monthName(now: Date = .now, calendar: Calendar = .current) -> String {
        Self.name(of: month, now: now, calendar: calendar)
    }

    /// The month before, by name ("November").
    func previousMonthName(now: Date = .now, calendar: Calendar = .current) -> String {
        Self.name(of: calendar.date(byAdding: .month, value: -1, to: month) ?? month, now: now, calendar: calendar)
    }

    private static func name(of month: Date, now: Date, calendar: Calendar) -> String {
        var style = Date.FormatStyle.dateTime.month(.wide)
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return calendar.isDate(month, equalTo: now, toGranularity: .year) ? month.formatted(style)
                                                                          : month.formatted(style.year())
    }

    /// "+3 games", "−2 games" or "Same number of games" compared with the month before;
    /// nil when there was nothing the month before.
    var gamesChangeText: String? {
        guard previousGames > 0 else { return nil }
        let change = games - previousGames
        if change == 0 { return "Same number of games" }
        return "\(change > 0 ? "+" : "−")\(abs(change)) \(abs(change) == 1 ? "game" : "games")"
    }

    /// "+6% accuracy", "−4% accuracy" or "Same accuracy"; nil when either month has no answers.
    var accuracyChangeText: String? {
        guard let now = accuracy, let before = previousAccuracy else { return nil }
        let change = Int(((now - before) * 100).rounded())
        if change == 0 { return "Same accuracy" }
        return "\(change > 0 ? "+" : "−")\(abs(change))% accuracy"
    }

    /// One friendly line for the top of the recap.
    var headline: String {
        if games == 0 { return "No games yet this month." }
        if let change = accuracy.flatMap({ now in previousAccuracy.map { now - $0 } }), change >= 0.05 {
            return "Your accuracy went up. Great progress!"
        }
        if previousGames > 0, games > previousGames { return "You played more than last month." }
        if activeDays >= 10 { return "You played on \(activeDays) different days." }
        if let bestCategory { return "\(bestCategory) was your strongest category." }
        return games == 1 ? "You played 1 game." : "You played \(games) games."
    }

    // MARK: Helpers

    private static func accuracy(of results: [GameResult]) -> Double? {
        let total = results.reduce(0) { $0 + $1.total }
        return total > 0 ? Double(results.reduce(0) { $0 + $1.score }) / Double(total) : nil
    }

    private static func mostPlayed(in results: [GameResult]) -> String? {
        let counts = Dictionary(grouping: results, by: \.category).mapValues(\.count)
        // Ties go to the alphabetically first name, so the answer never changes between launches.
        return counts.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key
    }

    private static func bestCategory(in results: [GameResult]) -> String? {
        let groups = Dictionary(grouping: results, by: \.category).filter { $0.value.count >= 2 }
        let scored = groups.compactMap { name, games in accuracy(of: games).map { (name, $0, games.count) } }
        return scored.max { ($0.1, $0.2, $1.0) < ($1.1, $1.2, $0.0) }?.0
    }

    /// The most days in a row with a game.
    private static func longestRun(in days: Set<Date>, calendar: Calendar) -> Int {
        var best = 0
        for day in days {
            // Only start counting at the first day of a run.
            guard let before = calendar.date(byAdding: .day, value: -1, to: day), !days.contains(before) else { continue }
            var length = 1
            var next = day
            while let following = calendar.date(byAdding: .day, value: 1, to: next), days.contains(following) {
                length += 1
                next = following
            }
            best = max(best, length)
        }
        return best
    }
}
