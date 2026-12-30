//
//  AuthValidation.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yusuf (202305253)
//  Input rules and the top-of-screen banner shared by the auth ViewModels.
//

import Foundation

/// Rules for email and password.
enum AuthValidation {
    static let minimumPasswordLength = 8

    static func isValidEmail(_ email: String) -> Bool {
        let pattern = #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#
        return email.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Returns an error message for the email field, or nil when it is fine.
    static func emailError(for email: String) -> String? {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return "Enter your email address" }
        if !isValidEmail(trimmed) { return "Enter a valid email address" }
        return nil
    }
}

/// The coloured message that slides in at the top of the screen.
struct Banner: Equatable {
    /// Red or green.
    enum Kind { case error, success }

    let kind: Kind
    let title: String
    let message: String

    static let fixFields = Banner(kind: .error,
                                  title: "Please fix the highlighted fields",
                                  message: "Check your details and try again.")
    static let loginFailed = Banner(kind: .error,
                                    title: "Login failed",
                                    message: "Check your details or reset your password.")
    static let resetSent = Banner(kind: .success,
                                  title: "Reset link sent",
                                  message: "Check your inbox for the next step.")
}
