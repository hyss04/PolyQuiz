//
//  ProfileModels.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//
//  Data shown on the Profile screens. Stored in Firestore under the user's document:
//      users/{uid}/results/{id}        one finished game (written by Practice / Rooms / Tournaments)
//      users/{uid}/notifications/{id}  messages for the user (written by other features)
//  Practice (Hasan) and Rooms (Jaffar) save a game with `session.saveGame(…)` when it ends
//  (see GameRecorder.swift), and the Profile reads it from here.
//

import Foundation

// MARK: - Game results

/// One finished quiz game, as shown in Quiz history and Game Review.
struct GameResult: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var category: String
    var difficulty: String              // "Easy", "Medium", "Hard"
    var score: Int                      // correct answers
    var total: Int                      // number of questions
    var place: Int?                     // 1 = won; nil for solo practice
    var playedAt: Date = .now
    var answers: [AnsweredQuestion] = []
    /// Points earned in a room or tournament, speed bonus included.
    /// nil for Practice games and for games saved before points were kept.
    var points: Int?
    /// The created quiz that was played (nil = mixed questions). Counts its plays for the creator.
    var quizID: String?

    /// 0...1
    var accuracy: Double { total > 0 ? Double(score) / Double(total) : 0 }
    var isWin: Bool { place == 1 }

    /// "Science · Hard"
    var title: String { "\(category) · \(difficulty)" }

    /// "1st", "2nd", "3rd", "4th"…
    var placeText: String? {
        guard let place else { return nil }
        let suffix: String
        switch (place % 10, place % 100) {
        case (1, let t) where t != 11: suffix = "st"
        case (2, let t) where t != 12: suffix = "nd"
        case (3, let t) where t != 13: suffix = "rd"
        default: suffix = "th"
        }
        return "\(place)\(suffix)"
    }
}

/// One question of a finished game.
struct AnsweredQuestion: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var question: String
    var yourAnswer: String
    var correctAnswer: String

    var isCorrect: Bool { yourAnswer == correctAnswer }
}

// MARK: - Notifications

struct AppNotification: Codable, Identifiable, Hashable {
    /// What the notification is about; decides its icon.
    enum Kind: String, Codable {
        case quizRejected, quizApproved, badge, friendRequest, tournament, weekly, general
    }

    var id: String = UUID().uuidString
    var kind: Kind
    var title: String
    var message: String
    var createdAt: Date = .now
    var isRead = false
}

// MARK: - Categories

// MARK: - Preferences (kept on the device, as the brief allows)

enum AppPreferences {
    static let notificationsKey = "notificationsEnabled"
    static let appearanceKey = "appearance"
}

/// Light / dark mode chosen in Settings. Automatic follows the iPhone's own setting.
enum AppAppearance: String, CaseIterable, Identifiable {
    case automatic = "Automatic"
    case light = "Light"
    case dark = "Dark"

    var id: Self { self }

    /// Icon for the Settings row.
    var icon: String {
        switch self {
        case .automatic: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    /// The saved choice, or Automatic if nothing (or something unknown) is saved.
    static func saved(in defaults: UserDefaults = .standard) -> AppAppearance {
        defaults.string(forKey: AppPreferences.appearanceKey).flatMap(AppAppearance.init(rawValue:)) ?? .automatic
    }
}
