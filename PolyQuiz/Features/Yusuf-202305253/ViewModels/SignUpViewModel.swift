//
//  SignUpViewModel.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yousif Marhoon (202305253)
//

import Foundation
import Observation

/// Which tab of the Sign Up / Log In switch is selected.
enum AuthMode: String, CaseIterable, Identifiable {
    case signUp = "Sign Up"
    case logIn = "Log In"

    var id: Self { self }
}

/// Roles a new user can choose on the Sign Up form.
/// Admin is not listed: admin accounts are not self-registered.
extension UserRole {
    static let selectableForSignUp: [UserRole] = [.Player, .QuizCreator, .ChallengeHost]

    var title: String {
        switch self {
        case .Player:        "Player"
        case .QuizCreator:   "Quiz Creator"
        case .ChallengeHost: "Challenge Host"
        case .Admin:         "Admin"
        }
    }
}

/// Holds the state and logic of the Welcome (Sign Up) screen.
/// The view only reads these properties and calls these methods (MVVM).
@Observable
final class SignUpViewModel {
    var mode: AuthMode = .signUp

    var fullName = ""
    var email = ""
    var password = ""
    var isPasswordVisible = false
    var role: UserRole = .Player

    /// Minimal check so the button only enables once every field has something in it.
    /// Full validation and the Firebase call come in the next step.
    var canSubmit: Bool {
        !fullName.trimmingCharacters(in: .whitespaces).isEmpty
            && !email.trimmingCharacters(in: .whitespaces).isEmpty
            && !password.isEmpty
    }

    func createAccount() {
        // TODO: validate fields and create the account with Firebase Auth.
    }
}
