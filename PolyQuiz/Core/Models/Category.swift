//
//  Category.swift
//  PolyQuiz
//
//  Shared quiz category used by Practice, Quiz Creator, AI Generator,
//  Rooms and Leaderboard so every feature agrees on the same list.
//

import Foundation

enum QuizCategory: String, Codable, CaseIterable, Identifiable {
    case reasoning = "Reasoning"
    case memory = "Memory"
    case language = "Language"
    case generalKnowledge = "General Knowledge"
    case bahrain = "Bahrain"
    case science = "Science"

    var id: String { rawValue }

    /// Category names as text, used by Home and Profile.
    static var all: [String] { allCases.map(\.rawValue) }

    /// SF Symbol shown on category tiles (placeholder until final icons).
    var icon: String {
        switch self {
        case .reasoning: "brain.head.profile"
        case .memory: "clock"
        case .language: "globe"
        case .generalKnowledge: "book"
        case .bahrain: "mappin.and.ellipse"
        case .science: "atom"
        }
    }
}
