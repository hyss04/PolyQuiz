//
//  PolyUser.swift
//  PolyQuiz
//
//  Sample player for Badges and Level & XP until they read real data.
//

import Foundation

/// The player's XP, level and pinned badges, kept on this phone.
struct PolyUser: Identifiable, Codable, Hashable {
    let id: String
    var fullName: String
    var username: String
    var email: String
    var role: UserRole
    var approvalStatus: AccountStatus
    var avatarName: String?
    var favoriteCategories: [String]
    var points: Int
    var xp: Int
    var streakDays: Int
    var gamesPlayed: Int
    var winRate: Double
    var averageScore: Double
    var pinnedBadgeIDs: [String] = []

    /// Derived from `xp` so the two can never drift apart.
    var level: Int { XPRules.level(forXP: xp) }

    static let sampleUsers: [PolyUser] = [
        PolyUser(
            id: "u1",
            fullName: "Hussain Alaali",
            username: "hussain_bh",
            email: "hussain@example.com",
            role: .Player,
            approvalStatus: .approved,
            avatarName: "person.crop.circle.fill",
            favoriteCategories: ["Science", "Bahrain"],
            points: 3200,
            xp: 1240,
            streakDays: 3,
            gamesPlayed: 42,
            winRate: 0.68,
            averageScore: 7.4
        ),
        PolyUser(
            id: "u2",
            fullName: "Noor Al Khalifa",
            username: "noor_q",
            email: "noor@example.com",
            role: .Player,
            approvalStatus: .approved,
            avatarName: "person.crop.circle.fill",
            favoriteCategories: ["General Knowledge", "Science"],
            points: 9000,
            xp: 6900,
            streakDays: 14,
            gamesPlayed: 120,
            winRate: 0.82,
            averageScore: 8.9
        )
    ]
}
