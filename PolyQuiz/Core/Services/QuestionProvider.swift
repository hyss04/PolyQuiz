//
//  QuestionProvider.swift
//  PolyQuiz
//
//  Where practice questions come from. Practice only depends on this
//  protocol; swap in a Firestore-backed provider when the data exists.
//

import Foundation

protocol QuestionProvider {
    func questions(
        category: QuizCategory,
        difficulty: QuestionDifficulty,
        count: Int
    ) async throws -> [QuizQuestion]
}

/// Built-in questions (see SampleQuestionBank). Picks questions at the
/// requested difficulty first, then the closest other difficulties.
struct SampleQuestionProvider: QuestionProvider {
    func questions(
        category: QuizCategory,
        difficulty: QuestionDifficulty,
        count: Int
    ) async throws -> [QuizQuestion] {
        let pool = SampleQuestionBank.all.filter { $0.category == category }
        let closestFirst = pool.shuffled().sorted {
            abs($0.difficulty.rank - difficulty.rank) < abs($1.difficulty.rank - difficulty.rank)
        }
        return Array(closestFirst.prefix(count)).shuffled()
    }
}
