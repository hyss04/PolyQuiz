//
//  AppEnvironment.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 05/12/2026.
//

import Foundation
import Observation

/// App-wide state. Created once per login in `MainTabView` and injected with
/// `.environment(session)`; read it in any view with
/// `@Environment(AppSessionStore.self) private var session`.
@Observable
final class AppSessionStore {
    var currentUser: PolyUser?
    var selectedRole: UserRole = .Player
    /// Selected tab lives here so any screen can jump to another tab.
    var selectedTab: AppTab = .home
    var isFirebaseConfigured: Bool

    // Badges (sample data until Firestore is connected)
    var badges: [Badge]
    var newBadge: Badge?

    // Practice: level saved per category ("80%+ levels up")
    var practiceLevels: [QuizCategory: QuestionDifficulty] = [:]

    // Daily Challenge (in memory for now; Firestore later)
    var dailyStreak = DailyStreak.sample(asOf: Date())
    /// Practice or daily sessions where every answer was right ("Perfect Score" badge).
    var perfectSessions = 0

    init(
        currentUser: PolyUser? = PolyUser.sampleUsers.first,
        isFirebaseConfigured: Bool = false,
        badges: [Badge] = Badge.samples,
        newBadge: Badge? = Badge.samples.first
    ) {
        self.currentUser = currentUser
        self.isFirebaseConfigured = isFirebaseConfigured
        self.badges = badges
        self.newBadge = newBadge
    }

    // MARK: Badges

    var pinnedBadgeIDs: [String] { currentUser?.pinnedBadgeIDs ?? [] }

    /// Pins the badge, or unpins it if already pinned. Only unlocked badges
    /// can be pinned, up to `BadgeRules.maxPinned`.
    func togglePin(_ badge: Badge) {
        guard var user = currentUser else { return }
        if let index = user.pinnedBadgeIDs.firstIndex(of: badge.id) {
            user.pinnedBadgeIDs.remove(at: index)
        } else if BadgeRules.pinState(for: badge, pinnedIDs: user.pinnedBadgeIDs) == .pinnable {
            user.pinnedBadgeIDs.append(badge.id)
        }
        currentUser = user
    }

    func dismissNewBadge() {
        newBadge = nil
    }

    func setRole(_ role: UserRole) {
        selectedRole = role
        currentUser?.role = role
    }

    func practiceLevel(for category: QuizCategory) -> QuestionDifficulty {
        practiceLevels[category] ?? .medium
    }

    /// Saves the new level for the category and awards the XP.
    func recordPractice(_ result: PracticeResult) {
        practiceLevels[result.category] = result.nextDifficulty
        currentUser?.xp += result.xpEarned
        currentUser?.gamesPlayed += 1
        if result.total > 0 && result.correct == result.total {
            perfectSessions += 1
        }
        refreshBadges()
    }

    // MARK: Daily Challenge

    /// Records today's Daily Challenge: streak, XP and badges.
    /// Returns nil if it was already played today (once a day).
    func completeDailyChallenge(correct: Int, total: Int, now: Date = Date()) -> DailyOutcome? {
        guard !dailyStreak.hasCompleted(on: now) else { return nil }

        let streakWasAlive = dailyStreak.currentStreak(asOf: now) > 0
        let previousBest = dailyStreak.bestStreak

        dailyStreak.markCompleted(on: now)
        let streak = dailyStreak.currentStreak(asOf: now)
        let isPerfect = total > 0 && correct == total
        let xp = XPRules.dailyChallengeXP(streakContinues: streakWasAlive, perfect: isPerfect)

        currentUser?.xp += xp
        currentUser?.gamesPlayed += 1
        currentUser?.streakDays = streak
        if isPerfect { perfectSessions += 1 }
        refreshBadges(now: now)

        return DailyOutcome(
            score: correct,
            total: total,
            streakDays: streak,
            xpEarned: xp,
            isNewBestStreak: streak > previousBest
        )
    }

    // MARK: Badge unlocking

    /// Updates badge progress from the player's stats. A newly unlocked
    /// badge becomes `newBadge` (shows the banner) and pays its XP reward.
    func refreshBadges(now: Date = Date()) {
        let stats = BadgeStats(
            currentStreak: dailyStreak.currentStreak(asOf: now),
            gamesPlayed: currentUser?.gamesPlayed ?? 0,
            perfectSessions: perfectSessions
        )
        let update = BadgeEngine.updated(badges, stats: stats)
        badges = update.badges

        for badge in update.newlyUnlocked {
            currentUser?.xp += badge.rewardXP
        }
        if let first = update.newlyUnlocked.first {
            newBadge = first
        }
    }
}
