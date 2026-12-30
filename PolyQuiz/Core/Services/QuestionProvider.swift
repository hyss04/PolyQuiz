//
//  QuestionProvider.swift
//  PolyQuiz
//
//  Where practice questions come from. Practice only depends on this
//  protocol; swap in a Firestore-backed provider when the data exists.
//

import Foundation

/// Where practice gets its questions from.
protocol QuestionProvider {
    func questions(
        category: QuizCategory,
        difficulty: QuestionDifficulty,
        count: Int
    ) async throws -> [QuizQuestion]
}

/// The questions of one created quiz, in the creator's order.
struct CreatedQuizProvider: QuestionProvider {
    let quiz: PlayableQuiz

    func questions(
        category: QuizCategory,
        difficulty: QuestionDifficulty,
        count: Int
    ) async throws -> [QuizQuestion] {
        quiz.questions
    }
}

/// The app's own questions, the same list Rooms uses. The difficulty decides the mix of
/// easy, medium and hard questions (see QuestionMix).
struct SharedQuestionProvider: QuestionProvider {
    func questions(
        category: QuizCategory,
        difficulty: QuestionDifficulty,
        count: Int
    ) async throws -> [QuizQuestion] {
        var generator = SystemRandomNumberGenerator()
        return SharedQuestionBank.pick(category, difficulty, count: count, using: &generator)
    }
}
