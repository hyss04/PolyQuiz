//
//  AppRoute.swift
//  PolyQuiz
//
//  Typed navigation destinations. Add a case here, then handle it in the
//  matching `.navigationDestination(for:)` in RootView.
//

import Foundation

enum AppTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case practice = "Practice"
    case rooms = "Rooms"
    case ranks = "Ranks"
    case profile = "Profile"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .home: "house"
        case .practice: "list.bullet.rectangle"
        case .rooms: "person.3"
        case .ranks: "chart.bar"
        case .profile: "person"
        }
    }
}

enum PracticeRoute: Hashable {
    case session(category: QuizCategory, difficulty: QuestionDifficulty, timed: Bool)
    case result(PracticeResult)
}
