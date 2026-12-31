//
//  Category.swift
//  PolyQuiz
//
//  Shared quiz category used by Practice, Quiz Creator, AI Generator,
//  Rooms and Leaderboard so every feature agrees on the same list.
//

import Foundation

/// The six categories used in the whole app.
enum QuizCategory: String, Codable, CaseIterable, Identifiable {
    case generalKnowledge = "General Knowledge"
    case bahrain = "Bahrain"
    case science = "Science"
    case math = "Math"
    case history = "History"
    case sports = "Sports"

    var id: String { rawValue }

    /// Data saved with a category that no longer exists (Reasoning, Memory, Language) still opens.
    init(from decoder: Decoder) throws {
        let name = try decoder.singleValueContainer().decode(String.self)
        self = QuizCategory(rawValue: name) ?? .generalKnowledge
    }

    /// Category names as text, used by Home and Profile.
    static var all: [String] { allCases.map(\.rawValue) }

    /// SF Symbol shown on category tiles.
    var icon: String {
        switch self {
        case .generalKnowledge: "lightbulb"
        case .bahrain: "mappin.and.ellipse"
        case .science: "flask"
        case .math: "function"
        case .history: "building.columns"
        case .sports: "figure.run"
        }
    }
}
