//
//  MistakesViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  "Review my mistakes": every question answered wrongly, from all saved games.
//

import Foundation
import Observation

/// A question the player got wrong in a game.
struct Mistake: Identifiable, Hashable {
    let id: String
    let question: String
    let yourAnswer: String
    let correctAnswer: String
    let category: String
    let playedAt: Date
    /// Answered correctly in a later game.
    let isFixed: Bool
}

/// State of the Review my mistakes screen (MVVM).
@Observable
final class MistakesViewModel {
    /// Mistakes still to fix, or all of them.
    enum Filter: String, CaseIterable {
        case toFix = "To fix"
        case all = "All"
    }

    /// The mistakes of one category.
    struct CategorySection: Identifiable {
        let category: String
        let mistakes: [Mistake]
        var id: String { category }
    }

    var filter: Filter = .toFix

    /// The same question can be missed in several games: only its latest miss is kept.
    /// A miss counts as fixed when a later game answers that question correctly.
    static func mistakes(from results: [GameResult]) -> [Mistake] {
        let games = results.sorted { $0.playedAt > $1.playedAt }      // newest first
        var seen = Set<String>()
        var list: [Mistake] = []
        for game in games {
            for answer in game.answers where !answer.isCorrect {
                let key = normalised(answer.question)
                guard seen.insert(key).inserted else { continue }
                let fixed = games.contains { later in
                    later.playedAt > game.playedAt
                        && later.answers.contains { normalised($0.question) == key && $0.isCorrect }
                }
                list.append(Mistake(id: "\(game.id)-\(answer.id)", question: answer.question,
                                    yourAnswer: answer.yourAnswer, correctAnswer: answer.correctAnswer,
                                    category: game.category, playedAt: game.playedAt, isFixed: fixed))
            }
        }
        return list
    }

    /// Grouped by category, biggest group first.
    func sections(_ results: [GameResult]) -> [CategorySection] {
        let shown = Self.mistakes(from: results).filter { filter == .all || !$0.isFixed }
        return Dictionary(grouping: shown, by: \.category)
            .map { CategorySection(category: $0.key, mistakes: $0.value) }
            .sorted { ($0.mistakes.count, $1.category) > ($1.mistakes.count, $0.category) }
    }

    static func toFixCount(_ results: [GameResult]) -> Int {
        mistakes(from: results).filter { !$0.isFixed }.count
    }

    private static func normalised(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
