//
//  DailyOutcome.swift
//  PolyQuiz
//
//  What the player gets after finishing the Daily Challenge.
//

import Foundation

/// Result of today's challenge.
struct DailyOutcome: Equatable {
    let score: Int
    let total: Int
    let streakDays: Int
    let xpEarned: Int
    let isNewBestStreak: Bool

    var isPerfect: Bool { total > 0 && score == total }
}
