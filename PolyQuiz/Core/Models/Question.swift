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
/// A question with a single option is a "Type answer" question: that option is the answer.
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
    /// Optional picture (JPEG).
    var imageData: Data?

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
        category: QuizCategory? = nil,
        imageData: Data? = nil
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
        self.imageData = imageData
    }

    /// The player types the answer instead of choosing it.
    var isTyped: Bool { options.count == 1 }
}

/// Checks a typed answer. Capital letters, accents, extra spaces, a full stop at the end and
/// "the" at the start don't matter; the spelling does.
enum TypedAnswer {
    static func matches(_ typed: String, _ correct: String) -> Bool {
        let answer = normalised(typed)
        return !answer.isEmpty && answer == normalised(correct)
    }

    static func normalised(_ text: String) -> String {
        let words = text
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en"))
            .replacingOccurrences(of: "\u{2019}", with: "'")          // the keyboard's curly apostrophe
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        var result = words
        while let last = result.last, ".!?,".contains(last), result.count > 1 { result.removeLast() }
        if result.hasPrefix("the ") { result.removeFirst(4) }
        return result.trimmingCharacters(in: .whitespaces)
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
