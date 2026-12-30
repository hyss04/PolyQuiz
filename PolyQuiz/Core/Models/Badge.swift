//
//  Badge.swift
//  PolyQuiz
//
//  Shared model: Profile (pinned badges), Leaderboard and Tournaments
//  all need badges, so it lives in Core rather than in a feature folder.
//

import Foundation

/// One badge and how far the player is.
struct Badge: Identifiable, Codable, Hashable {
    let id: String
    var title: String
    var summary: String
    var icon: String
    var progress: Int
    var goal: Int
    var rewardXP: Int
    var rewardNote: String?

    init(
        id: String,
        title: String,
        summary: String,
        icon: String = "star",
        progress: Int,
        goal: Int,
        rewardXP: Int = 0,
        rewardNote: String? = nil
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.icon = icon
        self.progress = progress
        self.goal = goal
        self.rewardXP = rewardXP
        self.rewardNote = rewardNote
    }

    var isUnlocked: Bool { progress >= goal }

    /// 0...1, used by the progress bar on the badge detail screen.
    var progressFraction: Double {
        goal > 0 ? min(Double(progress) / Double(goal), 1) : 0
    }

    /// e.g. "avatar frame + 300 XP"
    var rewardText: String {
        var parts: [String] = []
        if let rewardNote { parts.append(rewardNote) }
        if rewardXP > 0 { parts.append("\(rewardXP) XP") }
        return parts.joined(separator: " + ")
    }

    // Placeholder sample data (7 unlocked / 5 locked, matching the designs).
    static let samples: [Badge] = [
        Badge(id: "10wins", title: "10 Wins", summary: "Win 10 games", icon: "trophy", progress: 10, goal: 10, rewardXP: 50),
        Badge(id: "7streak", title: "7-Day Streak", summary: "Keep a 7-day streak", icon: "flame", progress: 7, goal: 7, rewardXP: 70),
        Badge(id: "firstwin", title: "First Win", summary: "Win your first game", icon: "star", progress: 1, goal: 1, rewardXP: 20),
        Badge(id: "top10", title: "Top 10", summary: "Reach the top 10 on the leaderboard", icon: "chart.bar", progress: 1, goal: 1, rewardXP: 100),
        Badge(id: "perfect", title: "Perfect Score", summary: "Get every answer right in a session", icon: "checkmark.seal", progress: 1, goal: 1, rewardXP: 100),
        Badge(id: "dailyx7", title: "Daily x7", summary: "Complete the daily challenge 7 days in a row", icon: "calendar", progress: 7, goal: 7, rewardXP: 100),
        Badge(id: "tournament", title: "Tournament", summary: "Complete a tournament", icon: "crown", progress: 1, goal: 1, rewardXP: 150),
        Badge(id: "100games", title: "100 Games", summary: "Play 100 games", icon: "gamecontroller", progress: 42, goal: 100, rewardXP: 200),
        Badge(id: "dailyx30", title: "Daily x30", summary: "Complete the daily challenge 30 days in a row.", icon: "calendar.badge.checkmark", progress: 7, goal: 30, rewardXP: 300, rewardNote: "avatar frame"),
        Badge(id: "creator", title: "Creator", summary: "Publish a quiz that gets approved", icon: "square.and.pencil", progress: 0, goal: 1, rewardXP: 100),
        Badge(id: "nightowl", title: "Night Owl", summary: "Play 5 games after midnight", icon: "moon.stars", progress: 0, goal: 5, rewardXP: 50),
        Badge(id: "speedster", title: "Speedster", summary: "Answer 10 questions in under 5 seconds each", icon: "bolt", progress: 0, goal: 10, rewardXP: 100)
    ]
}

extension [Badge] {
    /// The badges shown on the Profile: pinned ones first, then the other unlocked ones,
    /// then the locked ones that are closest to being unlocked.
    func forProfile(pinned: [String], count: Int = 5) -> [Badge] {
        let pinnedBadges = pinned.compactMap { id in first { $0.id == id && $0.isUnlocked } }
        let others = filter { badge in !pinnedBadges.contains { $0.id == badge.id } }
        let locked = others.filter { !$0.isUnlocked }.sorted { $0.progressFraction > $1.progressFraction }
        return Array((pinnedBadges + others.filter(\.isUnlocked) + locked).prefix(count))
    }
}
