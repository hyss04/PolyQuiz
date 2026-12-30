//
//  HistoryViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  "All games": every past result, grouped by month, with filters and search.
//

import Foundation
import Observation

/// Search and filters of All Games.
@Observable
final class HistoryViewModel {
    /// The outcome chips.
    enum Outcome: String, CaseIterable, Identifiable {
        case all = "All"
        case wins = "Wins"
        case otherPlaces = "Not won"
        case practice = "Practice"

        var id: Self { self }

        func matches(_ result: GameResult) -> Bool {
            switch self {
            case .all:         true
            case .wins:        result.isWin
            case .otherPlaces: result.place != nil && !result.isWin
            case .practice:    result.place == nil
            }
        }
    }

    /// One month of games, newest month first.
    struct MonthSection: Identifiable {
        let month: Date
        let results: [GameResult]

        var id: Date { month }
        var title: String { month.formatted(.dateTime.month(.wide).year()) }
    }

    var outcome: Outcome = .all
    /// nil = every category.
    var category: String?
    var searchText = ""

    var isFiltering: Bool {
        outcome != .all || category != nil || !searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    func clearFilters() {
        outcome = .all
        category = nil
        searchText = ""
    }

    /// The games that pass the filters and the search (search looks at the category,
    /// the difficulty and the question text).
    func filtered(_ results: [GameResult]) -> [GameResult] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return results.filter { result in
            outcome.matches(result)
                && (category == nil || result.category == category)
                && (query.isEmpty
                    || result.category.localizedCaseInsensitiveContains(query)
                    || result.difficulty.localizedCaseInsensitiveContains(query)
                    || result.answers.contains { $0.question.localizedCaseInsensitiveContains(query) })
        }
    }

    func sections(_ results: [GameResult], calendar: Calendar = .current) -> [MonthSection] {
        let byMonth = Dictionary(grouping: filtered(results)) { result in
            calendar.dateInterval(of: .month, for: result.playedAt)?.start ?? result.playedAt
        }
        return byMonth
            .map { MonthSection(month: $0.key, results: $0.value.sorted { $0.playedAt > $1.playedAt }) }
            .sorted { $0.month > $1.month }
    }
}
