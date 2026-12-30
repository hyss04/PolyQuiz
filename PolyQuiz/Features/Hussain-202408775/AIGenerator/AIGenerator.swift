//
//  AIGenerator.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import Foundation

/// One question made by the AI, before it is added to a quiz.
struct PolyGeneratedQuestion: Identifiable, Equatable {
    let id: UUID
    var prompt: String
    var options: [String]
    var correctIndex: Int
    var explanation: String
    var isSelected: Bool
    var isAIGenerated: Bool

    init(
        id: UUID = UUID(),
        prompt: String,
        options: [String],
        correctIndex: Int = 0,
        explanation: String,
        isSelected: Bool = true,
        isAIGenerated: Bool = true
    ) {
        self.id = id
        self.prompt = prompt
        self.options = options
        self.correctIndex = correctIndex
        self.explanation = explanation
        self.isSelected = isSelected
        self.isAIGenerated = isAIGenerated
    }
}

/// What the screen shows: the form, loading, the questions or an error.
enum AIGeneratorPhase: Equatable {
    case setup
    case generating
    case error(String)
    case review
}
