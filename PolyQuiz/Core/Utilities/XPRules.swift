//
//  XPRules.swift
//  PolyQuiz
//
//  Single source of truth for XP values and level thresholds, so
//  Practice, Daily Challenge, Rooms, Profile and the Level & XP screen
//  can never disagree.
//

import Foundation

/// How XP is earned and what each level needs.
enum XPRules {
    // MARK: Rewards (match the "How to earn XP" screen)
    static let perCorrectAnswer = 10
    static let dailyChallenge = 50
    static let roomWin = 100
    static let dailyStreakBonus = 20
    /// Extra XP for answering every Daily Challenge question correctly.
    /// (50 + 20 streak + 10 = the +80 on the "Perfect day!" screen.)
    static let perfectDayBonus = 10
    /// Timed practice: extra XP for a correct answer given with at least half the time left.
    static let speedBonus = 5

    /// XP for finishing the Daily Challenge. The streak bonus applies when
    /// the player already had a streak going.
    static func dailyChallengeXP(streakContinues: Bool, perfect: Bool) -> Int {
        dailyChallenge
            + (streakContinues ? dailyStreakBonus : 0)
            + (perfect ? perfectDayBonus : 0)
    }

    // MARK: Levels
    // Level n starts at 50 * n * (n - 1) total XP:
    // L1 = 0, L2 = 100, L3 = 300, L4 = 600, L5 = 1000, L6 = 1500 ...
    static func startXP(ofLevel level: Int) -> Int {
        let n = max(level, 1)
        return 50 * n * (n - 1)
    }

    static func level(forXP xp: Int) -> Int {
        let xp = max(xp, 0)
        var level = 1
        while xp >= startXP(ofLevel: level + 1) { level += 1 }
        return level
    }

    /// Placeholder titles until the final list is decided.
    static func title(forLevel level: Int) -> String {
        switch level {
        case ..<3: "Rookie"
        case 3...4: "Learner"
        case 5: "Explorer"
        case 6...9: "Quiz Master"
        default: "Legend"
        }
    }

    // MARK: Unlocks (placeholder list from the Level & XP screen)
    struct Unlock: Identifiable, Equatable {
        let level: Int
        let reward: String
        var id: Int { level }
    }

    static let unlocks: [Unlock] = [
        Unlock(level: 5, reward: "Avatar: Explorer"),
        Unlock(level: 6, reward: "Title: Quiz Master"),
        Unlock(level: 8, reward: "Avatar frame")
    ]

    /// The player's level and the XP to the next one.
    struct Progress: Equatable {
        let level: Int
        let xp: Int
        let nextLevelXP: Int

        var xpToNextLevel: Int { max(nextLevelXP - xp, 0) }
        /// Matches the Level & XP screen ("1,240 / 1,500 XP").
        var fraction: Double { nextLevelXP > 0 ? min(Double(xp) / Double(nextLevelXP), 1) : 0 }
    }

    static func progress(forXP xp: Int) -> Progress {
        let current = XPRules.level(forXP: xp)
        return Progress(level: current, xp: max(xp, 0), nextLevelXP: startXP(ofLevel: current + 1))
    }
}
