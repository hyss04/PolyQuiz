//
//  PracticeEngine.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 19/12/2026.
//
//  Pure rules for practice (no UI, easy to unit-test).
//

import Foundation

/// The rules of practice: the next level and the XP.
enum PracticeEngine {
    /// 80% or more correct moves the player up a level ("80%+ levels up").
    static let levelUpThreshold = 0.8
    /// Below 40% correct moves the player down a level.
    /// (Not in the designs yet: confirm or remove.)
    static let levelDownThreshold = 0.4

    static func nextDifficulty(
        after current: QuestionDifficulty,
        scoreFraction: Double
    ) -> QuestionDifficulty {
        if scoreFraction >= levelUpThreshold { return current.harder }
        if scoreFraction < levelDownThreshold { return current.easier }
        return current
    }

    static func xpEarned(correct: Int, speedBonuses: Int) -> Int {
        correct * XPRules.perCorrectAnswer + speedBonuses * XPRules.speedBonus
    }
}
