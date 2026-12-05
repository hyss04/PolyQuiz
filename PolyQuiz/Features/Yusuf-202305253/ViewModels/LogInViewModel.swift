//
//  LogInViewModel.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yousif Marhoon (202305253)
//

import Foundation
import Observation

/// A ready-made account used to log in quickly during the demo.
struct DemoAccount: Identifiable {
    let label: String
    let name: String
    let email: String
    let password: String
    let role: UserRole

    var id: String { email }

    /// One test account per role, so every feature can be shown in the demo.
    /// They are created in Firebase the first time their chip is used (debug builds only).
    static let all: [DemoAccount] = [
        DemoAccount(label: "Player",  name: "Demo Player",  email: "player@polyquiz.test",
                    password: "Player123",  role: .Player),
        DemoAccount(label: "Creator", name: "Demo Creator", email: "creator@polyquiz.test",
                    password: "Creator123", role: .QuizCreator),
        DemoAccount(label: "Host",    name: "Demo Host",    email: "host@polyquiz.test",
                    password: "Host1234",   role: .ChallengeHost),
        DemoAccount(label: "Admin",   name: "Demo Admin",   email: "admin@polyquiz.test",
                    password: "Admin123",   role: .Admin),
    ]
}

/// Holds the state and logic of the Log In form (MVVM).
@Observable
final class LogInViewModel {
    var email = "" { didSet { if emailError != nil { emailError = nil } } }
    var password = "" { didSet { if passwordError != nil { passwordError = nil } } }
    var isPasswordVisible = false

    var emailError: String?
    var passwordError: String?
    var banner: Banner?
    var isLoading = false

    /// Fills the form with a demo account's details.
    func fill(with account: DemoAccount) {
        email = account.email
        password = account.password
    }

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

            #if DEBUG
            // First time a demo account is used, create it (already approved).
            if problem.isWrongCredentials,
               let demo = DemoAccount.all.first(where: { $0.email == email && $0.password == password }),
               (try? await session.signUp(name: demo.name, email: demo.email, password: demo.password,
                                          role: demo.role, status: .approved)) != nil {
                return
            }
            #endif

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
