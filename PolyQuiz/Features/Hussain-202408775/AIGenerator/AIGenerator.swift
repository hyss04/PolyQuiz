//
//  AIGenerator.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import Foundation

struct PolyGeneratedQuestion: Identifiable, Equatable {
    let id: UUID
    var prompt: String
    var options: [String]
    var correctIndex: Int
    var explanation: String
    var isSelected: Bool
    var isAIGenerated: Bool
    var isUsable: Bool

    init(
        id: UUID = UUID(),
        prompt: String,
        options: [String],
        correctIndex: Int = 0,
        explanation: String,
        isSelected: Bool = true,
        isAIGenerated: Bool = true,
        isUsable: Bool = true
    ) {
        self.id = id
        self.prompt = prompt
        self.options = options
        self.correctIndex = correctIndex
        self.explanation = explanation
        self.isSelected = isSelected
        self.isAIGenerated = isAIGenerated
        self.isUsable = isUsable
    }
}

enum AIGeneratorPhase: Equatable {
    case setup
    case generating
    case error(String)
    case review
}
