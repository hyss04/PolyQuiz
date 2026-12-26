//
//  AppEnvironment.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 05/12/2026.
//

import Foundation
import Observation

/// App-wide state. Created once in `PolyQuizApp` and injected with
/// `.environment(session)`; read it in any view with
/// `@Environment(AppSessionStore.self) private var session`.
@Observable
final class AppSessionStore {
    var currentUser: PolyUser?
    var selectedRole: UserRole = .player
    /// Selected tab lives here so any screen can jump to another tab.
    var selectedTab: AppTab = .practice
    var isFirebaseConfigured: Bool

    // Badges (sample data until Firestore is connected)
    var badges: [Badge]
    var newBadge: Badge?

    // Practice: level saved per category ("80%+ levels up")
    var practiceLevels: [QuizCategory: QuestionDifficulty] = [:]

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
    }
}
