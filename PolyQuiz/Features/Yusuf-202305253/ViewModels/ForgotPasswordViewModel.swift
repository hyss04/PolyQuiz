//
//  ForgotPasswordViewModel.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yousif Marhoon (202305253)
//

import Foundation
import Observation

/// Holds the state of the Reset Password screen (MVVM).
@Observable
final class ForgotPasswordViewModel {
    var email: String { didSet { if emailError != nil { emailError = nil } } }
    var emailError: String?
    var banner: Banner?
    var isLoading = false

    /// The address the link was sent to; nil until a link has been sent.
    var sentTo: String?

    init(email: String = "") {
        self.email = email
    }

    /// Asks Firebase to email a password-reset link.
    func sendResetLink(using session: SessionStore) async {
        emailError = AuthValidation.emailError(for: email)
        guard emailError == nil, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let address = email.trimmingCharacters(in: .whitespaces)
        do {
            try await session.sendPasswordReset(to: address)
            sentTo = address
            banner = .resetSent
        } catch {
            let problem = AuthProblem(error)
            if problem.field == .email {
                emailError = problem.message
            } else {
                banner = Banner(kind: .error, title: "Couldn't send the link", message: problem.message)
            }
        }
    }
}
