//
//  Question.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import Foundation

enum QuestionDifficulty: String, Codable, CaseIterable, Identifiable {
    case easy = "Easy"
    case medium = "Medium"
    case hard = "Hard"

    var id: String { rawValue }
}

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

    init(
        id: String = UUID().uuidString,
        prompt: String,
        options: [String],
        correctIndex: Int,
        difficulty: QuestionDifficulty = .medium,
        timeLimitSeconds: Int = 20,
        explanation: String? = nil,
        isAIGenerated: Bool = false,
        isFlagged: Bool = false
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
    }
}
