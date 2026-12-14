//
//  User.swift
//  PolyQuiz
//
//  Created by BP-36-201-15 on 25/11/2026.
//  Firestore user profile (users/{uid}) added by Yousif Marhoon (202305253), Feature 1.
//

import Foundation

/// A PolyQuiz account, stored in Firestore at `users/{id}`.
/// `id` is the Firebase Auth user id (uid).
struct User: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var email: String
    var PFP: String?                       // profile picture URL (Cloudinary, later)
    var userRole: UserRole
    var status: AccountStatus
    var favouriteCategories: [String] = []
    var createdAt: Date = .now
    /// When the user agreed to the Terms of Service at sign-up (nil for accounts made before 14 Dec 2026).
    var termsAcceptedAt: Date? = nil

    /// First letter of the name, shown in the round avatar when there is no picture.
    var initial: String {
        name.first.map { String($0).uppercased() } ?? "?"
    }
}

enum UserRole: String, Codable, CaseIterable {
    case Player
    case QuizCreator
    case ChallengeHost
    case Admin
}

/// Quiz Creator and Challenge Host accounts start as `pending` until an Admin approves them.
enum AccountStatus: String, Codable {
    case approved
    case pending
}
