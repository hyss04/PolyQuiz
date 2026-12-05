//
//  SignUpViewModel.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yousif Marhoon (202305253)
//

import Foundation
import Observation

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

    /// Quiz Creator and Challenge Host accounts wait for an admin before they can be used.
    var needsAdminApproval: Bool {
        self == .QuizCreator || self == .ChallengeHost
    }
}

/// Holds the state and logic of the Sign Up form.
/// The view only reads these properties and calls these methods (MVVM).
@Observable
final class SignUpViewModel {
    var fullName = "" { didSet { if fullNameError != nil { fullNameError = nil } } }
    var email = "" { didSet { if emailError != nil { emailError = nil } } }
    var password = "" { didSet { if passwordError != nil { passwordError = nil } } }
    var confirmPassword = "" { didSet { if confirmPasswordError != nil { confirmPasswordError = nil } } }
    var isPasswordVisible = false
    var isConfirmPasswordVisible = false
    var role: UserRole = .Player

    // Errors shown under each field (nil = no error).
    var fullNameError: String?
    var emailError: String?
    var passwordError: String?
    var confirmPasswordError: String?

    var banner: Banner?
    var isLoading = false

    /// Checks every field and fills in the error messages. Returns true when all are valid.
    @discardableResult
    func validate() -> Bool {
        fullNameError = fullName.trimmingCharacters(in: .whitespaces).isEmpty
            ? "Enter your full name" : nil
        emailError = AuthValidation.emailError(for: email)
        passwordError = password.count < AuthValidation.minimumPasswordLength
            ? "At least \(AuthValidation.minimumPasswordLength) characters" : nil
        if confirmPassword.isEmpty {
            confirmPasswordError = "Re-enter your password"
        } else if confirmPassword != password {
            confirmPasswordError = "Passwords don't match"
        } else {
            confirmPasswordError = nil
        }

        let isValid = fullNameError == nil && emailError == nil && passwordError == nil
            && confirmPasswordError == nil
        banner = isValid ? nil : .fixFields
        return isValid
    }

    /// Creates the account. On success the session changes and ContentView
    /// moves on by itself (to Home, or to "Waiting for admin approval").
    func createAccount(using session: SessionStore) async {
        guard validate(), !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            try await session.signUp(name: fullName.trimmingCharacters(in: .whitespaces),
                                     email: email.trimmingCharacters(in: .whitespaces),
                                     password: password,
                                     role: role)
        } catch {
            let problem = AuthProblem(error)
            switch problem.field {
            case .email:    emailError = problem.message
            case .password: passwordError = problem.message
            case .none:     break
            }
            banner = problem.field == .none
                ? Banner(kind: .error, title: "Couldn't create account", message: problem.message)
                : .fixFields
        }
    }
}
