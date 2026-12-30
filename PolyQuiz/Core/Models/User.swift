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
    /// A bigger role the user asked for in Settings. An admin approves it in Accounts.
    var requestedRole: UserRole? = nil
    /// true while an admin has banned the account. Only admins can change it (Firestore rules).
    var isSuspended: Bool? = nil

    var isBanned: Bool { isSuspended == true }

    /// The favourites that are still in the app (Reasoning, Memory and Language were removed).
    var currentFavourites: [String] { favouriteCategories.filter(QuizCategory.all.contains) }

    /// First letter of the name, shown in the round avatar when there is no picture.
    var initial: String {
        name.first.map { String($0).uppercased() } ?? "?"
    }
}

/// Each role can do everything the role before it can:
/// Player (play) → Quiz Creator (+ quizzes) → Challenge Host (+ tournaments) → Admin (+ approvals and accounts).
enum UserRole: String, Codable, CaseIterable, Comparable {
    case Player
    case QuizCreator
    case ChallengeHost
    case Admin

    private var level: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    static func < (left: UserRole, right: UserRole) -> Bool { left.level < right.level }

    var canCreateQuizzes: Bool { self >= .QuizCreator }
    var canHostTournaments: Bool { self >= .ChallengeHost }

    /// The bigger roles a user can ask for. Only an admin can make someone an Admin.
    var requestable: [UserRole] { [.QuizCreator, .ChallengeHost].filter { $0 > self } }
}

/// Quiz Creator and Challenge Host accounts start as `pending` until an Admin approves them.
enum AccountStatus: String, Codable {
    case approved
    case pending
}
