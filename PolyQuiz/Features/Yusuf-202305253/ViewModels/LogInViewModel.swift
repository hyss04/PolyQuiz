//
//  LogInViewModel.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yusuf (202305253)
//

import Foundation
import Observation

/// Holds the state and logic of the Log In form (MVVM).
@Observable
final class LogInViewModel {
    var email = "" { didSet { if email != oldValue { emailError = nil } } }
    var password = "" { didSet { if password != oldValue { passwordError = nil } } }
    var isPasswordVisible = false

    var emailError: String?
    var passwordError: String?
    var banner: Banner?
    var isLoading = false

    @discardableResult
    func validate() -> Bool {
        emailError = AuthValidation.emailError(for: email)
        passwordError = password.isEmpty ? "Enter your password" : nil

        let isValid = emailError == nil && passwordError == nil
        banner = isValid ? nil : .fixFields
        return isValid
    }

    /// Logs in. On success the session changes and ContentView moves on to Home.
    func logIn(using session: SessionStore) async {
        guard validate(), !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let email = email.trimmingCharacters(in: .whitespaces)
        do {
            try await session.logIn(email: email, password: password)
        } catch {
            let problem = AuthProblem(error)
            if problem.isWrongCredentials {
                showLoginFailed()
            } else {
                banner = Banner(kind: .error, title: "Login failed", message: problem.message)
            }
        }
    }

    /// Shows the "Login failed" state from the Figma (wrong email or password).
    func showLoginFailed() {
        passwordError = "Incorrect email or password"
        banner = .loginFailed
    }
}
