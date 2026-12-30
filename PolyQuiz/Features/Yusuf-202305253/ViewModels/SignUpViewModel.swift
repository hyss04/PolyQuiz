//
//  SignUpViewModel.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yusuf (202305253)
//

import Foundation
import Observation

/// Roles a new user can choose on the Sign Up form.
/// Admin is not listed: admin accounts are not self-registered.
extension UserRole {
    static let selectableForSignUp: [UserRole] = [.Player, .QuizCreator, .ChallengeHost]

    /// Name of the role in the app.
    var title: String {
        switch self {
        case .Player:        "Player"
        case .QuizCreator:   "Quiz Creator"
        case .ChallengeHost: "Challenge Host"
        case .Admin:         "Admin"
        }
    }

    /// Icon of the role.
    var icon: String {
        switch self {
        case .Player:        "gamecontroller"
        case .QuizCreator:   "square.and.pencil"
        case .ChallengeHost: "trophy"
        case .Admin:         "checkmark.shield"
        }
    }

    static let ladderText = "Quiz Creators make quizzes. Challenge Hosts make quizzes and tournaments. An admin approves each request, and you can keep playing while you wait."

    /// Quiz Creator and Challenge Host accounts wait for an admin before they can be used.
    var needsAdminApproval: Bool {
        self == .QuizCreator || self == .ChallengeHost || self == .Admin
    }
}

/// Holds the state and logic of the Sign Up form.
/// The view only reads these properties and calls these methods (MVVM).
@Observable
final class SignUpViewModel {
    var fullName = "" { didSet { if fullName != oldValue { fullNameError = nil } } }
    var email = "" { didSet { if email != oldValue { emailError = nil } } }
    var password = "" { didSet { if password != oldValue { passwordError = nil } } }
    var confirmPassword = "" { didSet { if confirmPassword != oldValue { confirmPasswordError = nil } } }
    var isPasswordVisible = false
    var isConfirmPasswordVisible = false
    var role: UserRole = .Player
    /// The "I agree to the Terms of Service" box. An account can't be created without it.
    var hasAcceptedTerms = false { didSet { if hasAcceptedTerms { termsError = nil } } }
    var isTermsShown = false

    // Errors shown under each field (nil = no error).
    var fullNameError: String?
    var emailError: String?
    var passwordError: String?
    var confirmPasswordError: String?
    var termsError: String?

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

        termsError = hasAcceptedTerms ? nil : "Agree to the Terms of Service to create an account"

        let isValid = fullNameError == nil && emailError == nil && passwordError == nil
            && confirmPasswordError == nil && termsError == nil
        banner = isValid ? nil : .fixFields
        return isValid
    }

    /// "I Agree" on the Terms screen: ticks the box and closes the screen.
    func agreeToTerms() {
        hasAcceptedTerms = true
        isTermsShown = false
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
