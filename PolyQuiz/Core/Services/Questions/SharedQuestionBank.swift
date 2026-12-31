//
//  SharedQuestionBank.swift
//  PolyQuiz
//
//  The one list of built-in questions. Practice, Rooms, Tournaments, the Daily Challenge and the
//  ready-made quizzes all take their questions from here.
//
//  60 questions per category: 20 easy, 20 medium and 20 hard (one file per category).
//  The difficulty a player picks decides the mix, see `QuestionMix`.
//

import Foundation

/// The 360 questions that practice, rooms, tournaments and the daily challenge share.
enum SharedQuestionBank {
    /// One question: the correct answer first, then three wrong ones, then why.
    typealias Item = (text: String, correct: String, wrong: [String], why: String)

    /// The questions as they are written in the app.
    static let original: [QuizQuestion] = QuizCategory.allCases.flatMap { category in
        QuestionDifficulty.allCases.flatMap { difficulty in
            items(category, difficulty).enumerated().map { index, item in
                question(item, id: "\(prefix(category))-\(difficulty.rawValue.lowercased())-\(index + 1)",
                         category: category, difficulty: difficulty)
            }
        }
    }

    /// The questions games use: the original ones with the admins' changes (QuestionEdits.swift).
    private(set) static var all = original
    private static var byID = Dictionary(uniqueKeysWithValues: original.map { ($0.id, $0) })

    /// Edits questions and takes out the removed ones.
    static func apply(_ edits: [String: QuestionEdit]) {
        all = original.compactMap { question in
            guard let edit = edits[question.id] else { return question }
            return edit.applied(to: question)
        }
        byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    }

    /// e.g. "bh-easy-1". nil when there is no such question, or an admin removed it.
    static func question(_ id: String) -> QuizQuestion? { byID[id] }

    static func questions(in category: QuizCategory) -> [QuizQuestion] {
        all.filter { $0.category == category }
    }

    /// `count` different questions, mixed for the picked difficulty and in random order.
    /// The same generator gives the same questions, so every phone in a game can work them out.
    static func pick(_ category: QuizCategory, _ difficulty: QuestionDifficulty, count: Int,
                     using generator: inout some RandomNumberGenerator) -> [QuizQuestion] {
        // the original list is shuffled, so an edit never changes the order of the other questions
        let pool = original.filter { $0.category == category }.shuffled(using: &generator)
            .compactMap { question($0.id) }
        let mix = QuestionMix(difficulty, count: count)
        var picked: [QuizQuestion] = []
        for level in QuestionDifficulty.allCases {
            picked += pool.filter { $0.difficulty == level }.prefix(mix.count(level))
        }
        // a very long game can need more of one level than there are: fill up with the others
        let used = Set(picked.map(\.id))
        picked += pool.filter { !used.contains($0.id) }.prefix(max(0, count - picked.count))
        return picked.shuffled(using: &generator)
    }

    /// The 20 questions of one category and level.
    private static func items(_ category: QuizCategory, _ difficulty: QuestionDifficulty) -> [Item] {
        switch (category, difficulty) {
        case (.generalKnowledge, .easy):   GeneralKnowledgeQuestions.easy
        case (.generalKnowledge, .medium): GeneralKnowledgeQuestions.medium
        case (.generalKnowledge, .hard):   GeneralKnowledgeQuestions.hard
        case (.bahrain, .easy):            BahrainQuestions.easy
        case (.bahrain, .medium):          BahrainQuestions.medium
        case (.bahrain, .hard):            BahrainQuestions.hard
        case (.science, .easy):            ScienceQuestions.easy
        case (.science, .medium):          ScienceQuestions.medium
        case (.science, .hard):            ScienceQuestions.hard
        case (.math, .easy):               MathQuestions.easy
        case (.math, .medium):             MathQuestions.medium
        case (.math, .hard):               MathQuestions.hard
        case (.history, .easy):            HistoryQuestions.easy
        case (.history, .medium):          HistoryQuestions.medium
        case (.history, .hard):            HistoryQuestions.hard
        case (.sports, .easy):             SportsQuestions.easy
        case (.sports, .medium):           SportsQuestions.medium
        case (.sports, .hard):             SportsQuestions.hard
        }
    }

    private static func prefix(_ category: QuizCategory) -> String {
        switch category {
        case .generalKnowledge: "gk"
        case .bahrain: "bh"
        case .science: "sc"
        case .math: "ma"
        case .history: "hi"
        case .sports: "sp"
        }
    }

    private static func question(_ item: Item, id: String, category: QuizCategory,
                                 difficulty: QuestionDifficulty) -> QuizQuestion {
        // the id decides the place of the correct answer, so it is the same on every phone
        var generator = SeededGenerator(seed: id)
        let options = ([item.correct] + item.wrong).shuffled(using: &generator)
        return QuizQuestion(id: id, prompt: item.text, options: options,
                            correctIndex: options.firstIndex(of: item.correct) ?? 0,
                            difficulty: difficulty, explanation: item.why, category: category)
    }
}

/// How many easy, medium and hard questions a game gets. For 10 questions:
/// Easy = 7 / 2 / 1, Medium = 3 / 5 / 2, Hard = 1 / 3 / 6.
struct QuestionMix: Equatable {
    let easy: Int
    let medium: Int
    let hard: Int

    init(_ picked: QuestionDifficulty, count: Int) {
        let count = max(0, count)
        // out of 10, so everything stays in whole numbers
        let shares: [Int] = switch picked {
        case .easy:   [7, 2, 1]
        case .medium: [3, 5, 2]
        case .hard:   [1, 3, 6]
        }
        var counts = shares.map { $0 * count / 10 }
        // Rounding down can leave a few questions over. They go to the level that lost the most,
        // and to the one closest to the picked difficulty when two levels lost the same.
        let order = shares.indices.sorted { a, b in
            let lostA = shares[a] * count % 10, lostB = shares[b] * count % 10
            return lostA != lostB ? lostA > lostB : abs(a - picked.rank) < abs(b - picked.rank)
        }
        for index in order.prefix(count - counts.reduce(0, +)) { counts[index] += 1 }
        (easy, medium, hard) = (counts[0], counts[1], counts[2])
    }

    func count(_ level: QuestionDifficulty) -> Int {
        switch level {
        case .easy: easy
        case .medium: medium
        case .hard: hard
        }
    }

    /// "7 easy · 2 medium · 1 hard"
    var text: String {
        QuestionDifficulty.allCases.filter { count($0) > 0 }
            .map { "\(count($0)) \($0.rawValue.lowercased())" }
            .joined(separator: " · ")
    }
}
