//
//  BadgeEngine.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 28/12/2026.
//
//  Pure rules (no UI): turns player stats into badge progress and says
//  which badges just unlocked. Games, wins, perfect scores and night games
//  come from the player's saved games in Firestore, rooms included; the
//  streak badges from the Daily Challenge. Top 10, Tournament, Creator and
//  Speedster need data that isn't saved with a game and are skipped.
//

import Foundation

/// The numbers the badges are counted from.
struct BadgeStats: Equatable {
    var currentStreak = 0
    var gamesPlayed = 0
    var perfectSessions = 0
    var nightGames = 0
    var wins = 0
}

extension BadgeStats {
    /// Counts the player's saved games (Practice, Daily Challenge, Rooms and Tournaments).
    /// The streak is not included: it belongs to the Daily Challenge.
    init(results: [GameResult], calendar: Calendar = .current) {
        self.init(
            gamesPlayed: results.count,
            perfectSessions: results.filter { $0.total > 0 && $0.score == $0.total }.count,
            nightGames: results.filter { calendar.component(.hour, from: $0.playedAt) < 5 }.count,
            wins: results.filter(\.isWin).count
        )
    }
}

/// Turns the player's numbers into badge progress.
enum BadgeEngine {
    /// Progress never goes backwards: a broken streak doesn't lock a badge again.
    static func updated(
        _ badges: [Badge],
        stats: BadgeStats
    ) -> (badges: [Badge], newlyUnlocked: [Badge]) {
        var result = badges
        var newlyUnlocked: [Badge] = []

        for index in result.indices {
            let old = result[index]
            guard let value = measuredProgress(for: old.id, stats: stats) else { continue }

            var badge = old
            // Unlocked badges stay unlocked; locked ones show the current value.
            badge.progress = old.isUnlocked ? old.progress : value
            result[index] = badge

            if !old.isUnlocked && badge.isUnlocked {
                newlyUnlocked.append(badge)
            }
        }
        return (result, newlyUnlocked)
    }

    /// The number that counts for this badge. Nil if it isn't tracked yet.
    private static func measuredProgress(for id: String, stats: BadgeStats) -> Int? {
        switch id {
        case "7streak", "dailyx7", "dailyx30": return stats.currentStreak
        case "100games": return stats.gamesPlayed
        case "nightowl": return stats.nightGames
        case "perfect": return stats.perfectSessions
        case "firstwin", "10wins": return stats.wins
        default: return nil
        }
    }
}
