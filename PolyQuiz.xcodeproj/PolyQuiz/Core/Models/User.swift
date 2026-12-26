//
//  User.swift
//  PolyQuiz
//
//  Created by BP-36-201-15 on 25/11/2026.
//

import Foundation

enum UserRole: String, Codable, CaseIterable, Identifiable {
    case player = "Player"
    case quizCreator = "Quiz Creator"
    case challengeHost = "Challenge Host"
    case admin = "Admin"

    var id: String { rawValue }
}

enum AccountApprovalStatus: String, Codable {
    case approved
    case pending
    case suspended
}

struct PolyUser: Identifiable, Codable, Hashable {
    let id: String
    var fullName: String
    var username: String
    var email: String
    var role: UserRole
    var approvalStatus: AccountApprovalStatus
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
            role: .player,
            approvalStatus: .approved,
            avatarName: "person.crop.circle.fill",
            favoriteCategories: ["Reasoning", "Bahrain"],
            points: 3200,
            xp: 1240,
            streakDays: 5,
            gamesPlayed: 42,
            winRate: 0.68,
            averageScore: 7.4
        ),
        PolyUser(
            id: "u2",
            fullName: "Noor Al Khalifa",
            username: "noor_q",
            email: "noor@example.com",
            role: .player,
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
