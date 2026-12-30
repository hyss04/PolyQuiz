//
//  Badges.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 26/12/2026.
//
//  Badge rules (no UI): pinning limits, hints, and where each badge's
//  "Go to ..." button should take the player.
//

import Foundation

/// Where a locked badge's call-to-action button sends the player.
enum BadgeAction {
    case dailyChallenge
    case practice
    case rooms
    case createQuiz

    /// Text of the button.
    var title: String {
        switch self {
        case .dailyChallenge: return "Go to Daily Challenge"
        case .practice: return "Start Practicing"
        case .rooms: return "Join a Room"
        case .createQuiz: return "Create a Quiz"
        }
    }

    /// Tab to switch to. The Daily Challenge is in the Practice menu; quizzes are created from Home.
    var tab: AppTab {
        switch self {
        case .dailyChallenge: return .practice
        case .practice: return .practice
        case .rooms: return .rooms
        case .createQuiz: return .home
        }
    }
}

/// Rules for pinning, and the hints.
enum BadgeRules {
    /// How many badges can be pinned to the profile at once.
    static let maxPinned = 3

    /// Whether the badge can be pinned.
    enum PinState {
        case pinnable
        case pinned
        case full
        case locked
    }

    static func pinState(for badge: Badge, pinnedIDs: [String]) -> PinState {
        guard badge.isUnlocked else { return .locked }
        if pinnedIDs.contains(badge.id) { return .pinned }
        return pinnedIDs.count >= maxPinned ? .full : .pinnable
    }

    /// What to do to unlock the badge.
    static func hint(for badge: Badge) -> String {
        switch badge.id {
        case "7streak", "dailyx7", "dailyx30": return "Keep your streak going to unlock it."
        case "10wins", "firstwin": return "Finish first in a room to unlock it."
        case "100games": return "Every game you play counts toward it."
        case "top10": return "Climb the leaderboard to unlock it."
        case "perfect": return "Answer every question correctly in one session."
        case "tournament": return "Play in a tournament to unlock it."
        case "creator": return "Get one of your quizzes approved."
        case "nightowl": return "Play after midnight."
        case "speedster": return "Answer quickly in timed mode."
        default: return "Keep playing to unlock it."
        }
    }

    static func action(for badge: Badge) -> BadgeAction? {
        switch badge.id {
        case "7streak", "dailyx7", "dailyx30": return .dailyChallenge
        case "100games", "perfect", "nightowl", "speedster": return .practice
        case "10wins", "firstwin", "top10", "tournament": return .rooms   // Practice has no winner
        case "creator": return .createQuiz
        default: return nil
        }
    }

    /// "7 / 30 days" or "42 / 100"
    static func progressText(for badge: Badge) -> String {
        let unit: String
        switch badge.id {
        case "7streak", "dailyx7", "dailyx30": unit = " days"
        default: unit = ""
        }
        return "\(min(badge.progress, badge.goal)) / \(badge.goal)\(unit)"
    }
}
