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
    /// Selected tab lives here so any screen can jump to another tab.
    var selectedTab: AppTab = .home
    /// The part of the Rooms tab another screen asked for (Home's buttons).
    var playRequest: PlayHubRequest?
    var isFirebaseConfigured: Bool

    // Badges
    var badges: [Badge]
    var newBadge: Badge?

    // Practice: level saved per category ("80%+ levels up")
    var practiceLevels: [QuizCategory: QuestionDifficulty] = [:]

    // Daily Challenge (in memory for now; Firestore later)
    var dailyStreak = DailyStreak.sample(asOf: Date())
    /// Practice or daily sessions where every answer was right ("Perfect Score" badge).
    var perfectSessions = 0
    var nightGames = 0
    var badgeAction: BadgeAction?
    /// Unfinished daily challenge, so leaving it doesn't restart it.
    var dailyRun: PracticeSession?
    var dailyRunDate = Date()
    private var queuedBadges: [Badge] = []
    /// Counted from the player's games in Firestore (see `updateBadges(from:)`).
    private var savedGameStats = BadgeStats()
    private var storageKey: String?

    /// What is kept on the phone.
    private struct Saved: Codable {
        var xp: Int, games: Int, perfect: Int, night: Int, best: Int
        var pins: [String]
        var badges: [Badge]
        var levels: [QuizCategory: QuestionDifficulty]
        var days: Set<Date>
    }

    /// Replaces the sample data with this player's progress (stored on this device).
    func restore(for userID: String) {
        let key = "progress.\(userID)"
        guard storageKey != key else { return }
        storageKey = key
        let saved = UserDefaults.standard.data(forKey: key)
            .flatMap { try? JSONDecoder().decode(Saved.self, from: $0) }
        currentUser?.xp = saved?.xp ?? 0
        currentUser?.gamesPlayed = saved?.games ?? 0
        currentUser?.pinnedBadgeIDs = saved?.pins ?? []
        perfectSessions = saved?.perfect ?? 0
        nightGames = saved?.night ?? 0
        practiceLevels = saved?.levels ?? [:]
        dailyStreak = DailyStreak(completedDays: saved?.days ?? [], bestStreak: saved?.best ?? 0)
        // only the progress is taken from the phone, so names and icons are always the current ones
        let progress = Dictionary((saved?.badges ?? []).map { ($0.id, $0.progress) }) { $1 }
        badges = Badge.samples.map { var b = $0; b.progress = progress[$0.id] ?? 0; return b }
        newBadge = nil
        savedGameStats = BadgeStats()
        refreshBadges()
    }

    private func persist() {
        guard let storageKey, let user = currentUser else { return }
        let saved = Saved(xp: user.xp, games: user.gamesPlayed, perfect: perfectSessions,
                          night: nightGames, best: dailyStreak.bestStreak, pins: user.pinnedBadgeIDs,
                          badges: badges, levels: practiceLevels, days: dailyStreak.completedDays)
        UserDefaults.standard.set(try? JSONEncoder().encode(saved), forKey: storageKey)
    }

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
        persist()
    }

    func dismissNewBadge() {
        newBadge = queuedBadges.isEmpty ? nil : queuedBadges.removeFirst()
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
        if Calendar.current.component(.hour, from: Date()) < 5 { nightGames += 1 }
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

    /// Called when the saved games load or change, so badges also count room games
    /// and games played on another phone.
    func updateBadges(from results: [GameResult]) {
        savedGameStats = BadgeStats(results: results)
        refreshBadges()
    }

    /// Updates badge progress from the player's stats. A newly unlocked
    /// badge becomes `newBadge` (shows the banner) and pays its XP reward.
    func refreshBadges(now: Date = Date()) {
        let stats = BadgeStats(
            currentStreak: dailyStreak.currentStreak(asOf: now),
            // The same game is in both counts, so take the higher one instead of adding them.
            gamesPlayed: max(currentUser?.gamesPlayed ?? 0, savedGameStats.gamesPlayed),
            perfectSessions: max(perfectSessions, savedGameStats.perfectSessions),
            nightGames: max(nightGames, savedGameStats.nightGames),
            wins: savedGameStats.wins
        )
        let update = BadgeEngine.updated(badges, stats: stats)
        badges = update.badges

        for badge in update.newlyUnlocked {
            currentUser?.xp += badge.rewardXP
        }
        queuedBadges += update.newlyUnlocked
        if newBadge == nil, !queuedBadges.isEmpty { newBadge = queuedBadges.removeFirst() }
        persist()
    }
}
