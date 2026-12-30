//
//  ProgressViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  Works out the My Progress chart and category scores from the player's games.
//

import Foundation
import Observation

/// My Progress screen (MVVM). The games come from ProfileViewModel, so nothing is loaded twice.
@Observable
final class ProgressViewModel {
    /// The time range of the charts.
    enum Period: String, CaseIterable, Identifiable {
        case week = "Week"
        case month = "Month"
        case allTime = "All time"

        var id: Self { self }
    }

    /// One bar of the accuracy chart. `accuracy` is nil when no game was played in that slot.
    struct Bar: Identifiable {
        let id: Int
        let label: String
        let accuracy: Double?
        let isCurrent: Bool
    }

    /// Average score in one category.
    struct CategoryScore: Identifiable {
        let name: String
        let accuracy: Double
        var id: String { name }
    }

    var period: Period = .week
    /// Updated by the screen when new games arrive (live).
    var results: [GameResult]
    private let calendar = Calendar.current

    init(results: [GameResult]) {
        self.results = results
    }

    /// Games inside the chosen period.
    var resultsInPeriod: [GameResult] {
        let now = Date.now
        switch period {
        case .week:
            let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now))!
            return results.filter { $0.playedAt >= start }
        case .month:
            let start = calendar.date(byAdding: .day, value: -27, to: calendar.startOfDay(for: now))!
            return results.filter { $0.playedAt >= start }
        case .allTime:
            return results
        }
    }

    /// Average accuracy in the period (0…1), nil when there were no games.
    var averageAccuracy: Double? { Self.average(resultsInPeriod) }

    /// Average accuracy in the period, e.g. "78% avg".
    var averageText: String {
        guard let average = averageAccuracy else { return "No games" }
        return average.formatted(.percent.precision(.fractionLength(0))) + " avg"
    }

    /// One bar per day, week or month, for the chosen period.
    var bars: [Bar] {
        let today = calendar.startOfDay(for: .now)
        switch period {
        case .week:
            // The last 7 days, today on the right (as in the Figma).
            return (0..<7).map { index in
                let day = calendar.date(byAdding: .day, value: index - 6, to: today)!
                let games = results.filter { calendar.isDate($0.playedAt, inSameDayAs: day) }
                let letter = day.formatted(.dateTime.weekday(.narrow))
                return Bar(id: index, label: letter, accuracy: Self.average(games), isCurrent: index == 6)
            }
        case .month:
            // The last 4 weeks.
            return (0..<4).map { index in
                let end = calendar.date(byAdding: .day, value: (index - 3) * 7 + 1, to: today)!
                let start = calendar.date(byAdding: .day, value: -7, to: end)!
                let games = results.filter { $0.playedAt >= start && $0.playedAt < end }
                return Bar(id: index, label: "W\(index + 1)", accuracy: Self.average(games), isCurrent: index == 3)
            }
        case .allTime:
            // The last 6 months.
            return (0..<6).map { index in
                let month = calendar.date(byAdding: .month, value: index - 5, to: today)!
                let games = results.filter { calendar.isDate($0.playedAt, equalTo: month, toGranularity: .month) }
                let label = month.formatted(.dateTime.month(.abbreviated))
                return Bar(id: index, label: label, accuracy: Self.average(games), isCurrent: index == 5)
            }
        }
    }

    /// Accuracy per category in the period, best first.
    var categoryScores: [CategoryScore] {
        Dictionary(grouping: resultsInPeriod, by: \.category)
            .compactMap { name, games in
                Self.average(games).map { CategoryScore(name: name, accuracy: $0) }
            }
            .sorted { $0.accuracy > $1.accuracy }
    }

    /// Both labels need at least two categories to compare: with one, "strongest" means nothing.
    var strongest: CategoryScore? {
        categoryScores.count > 1 ? categoryScores.first : nil
    }

    var needsWork: CategoryScore? {
        categoryScores.count > 1 ? categoryScores.last : nil
    }

    var lastGame: GameResult? { results.first }

    private static func average(_ games: [GameResult]) -> Double? {
        guard !games.isEmpty else { return nil }
        return games.map(\.accuracy).reduce(0, +) / Double(games.count)
    }
}
