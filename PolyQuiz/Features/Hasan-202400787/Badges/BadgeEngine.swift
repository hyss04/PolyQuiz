//
//  BadgeEngine.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 28/12/2026.
//
//  Pure rules (no UI): turns player stats into badge progress and says
//  which badges just unlocked. Only badges whose rule can be measured
//  today are handled; the rest (wins, top 10, tournament, creator,
//  night owl, speedster) need Rooms / Creator data and are skipped.
//

import Foundation

struct BadgeStats: Equatable {
    var currentStreak = 0
    var gamesPlayed = 0
    var perfectSessions = 0
    var nightGames = 0
}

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

    private static func measuredProgress(for id: String, stats: BadgeStats) -> Int? {
        switch id {
        case "7streak", "dailyx7", "dailyx30": return stats.currentStreak
        case "100games": return stats.gamesPlayed
        case "nightowl": return stats.nightGames
        case "perfect": return stats.perfectSessions
        default: return nil
        }
    }
}
