//
//  Question.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import Foundation

/// The three levels of a question.
enum QuestionDifficulty: String, Codable, CaseIterable, Identifiable {
    case easy = "Easy"
    case medium = "Medium"
    case hard = "Hard"

    var id: String { rawValue }
}

/// One question with its options, answer and explanation.
struct QuizQuestion: Identifiable, Codable, Hashable {
    let id: String
    var prompt: String
    var options: [String]
    var correctIndex: Int
    var difficulty: QuestionDifficulty
    var timeLimitSeconds: Int
    var explanation: String?
    var isAIGenerated: Bool
    var isFlagged: Bool
    /// Optional, so questions saved without a category still decode.
    var category: QuizCategory?

    init(
        id: String = UUID().uuidString,
        prompt: String,
        options: [String],
        correctIndex: Int,
        difficulty: QuestionDifficulty = .medium,
        timeLimitSeconds: Int = 20,
        explanation: String? = nil,
        isAIGenerated: Bool = false,
        isFlagged: Bool = false,
        category: QuizCategory? = nil
    ) {
        self.id = id
        self.prompt = prompt
        self.options = options
        self.correctIndex = correctIndex
        self.difficulty = difficulty
        self.timeLimitSeconds = timeLimitSeconds
        self.explanation = explanation
        self.isAIGenerated = isAIGenerated
        self.isFlagged = isFlagged
        self.category = category
    }
}

extension QuestionDifficulty {
    var rank: Int {
        switch self {
        case .easy: return 0
        case .medium: return 1
        case .hard: return 2
        }
    }

    var harder: QuestionDifficulty {
        switch self {
        case .easy: return .medium
        case .medium, .hard: return .hard
        }
    }

    var easier: QuestionDifficulty {
        switch self {
        case .easy, .medium: return .easy
        case .hard: return .medium
        }
    }
}
