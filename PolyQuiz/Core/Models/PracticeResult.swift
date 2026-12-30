//
//  PracticeResult.swift
//  PolyQuiz
//
//  Outcome of one practice session. Also used as a navigation value
//  (PracticeRoute.result), so it is Hashable.
//

import Foundation

/// Result of one practice game.
struct PracticeResult: Hashable {
    /// One question and what the player answered.
    struct Answer: Hashable, Identifiable {
        let id: String
        let prompt: String
        let correctAnswer: String
        /// nil when the timer ran out before an answer was chosen.
        let selectedAnswer: String?
        let explanation: String?

        var isCorrect: Bool { selectedAnswer == correctAnswer }
    }

    let category: QuizCategory
    let difficulty: QuestionDifficulty
    let timed: Bool
    let answers: [Answer]
    let xpEarned: Int
    let nextDifficulty: QuestionDifficulty

    var total: Int { answers.count }
    var correct: Int { answers.filter(\.isCorrect).count }
    var fraction: Double { total > 0 ? Double(correct) / Double(total) : 0 }
}
