//
//  ChangePasswordViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//

import Foundation
import Observation

/// State of the Change Password form (MVVM).
@Observable
final class ChangePasswordViewModel {
    var currentPassword = "" { didSet { if currentPassword != oldValue { currentError = nil } } }
    var newPassword = "" { didSet { if newPassword != oldValue { newError = nil } } }
    var confirmPassword = "" { didSet { if confirmPassword != oldValue { confirmError = nil } } }
    var isCurrentVisible = false
    var isNewVisible = false
    var isConfirmVisible = false

    var currentError: String?
    var newError: String?
    var confirmError: String?
    var banner: Banner?
    var isSaving = false

    static let rule = "At least 8 characters with 1 number."

    /// Checks all fields and sets their errors.
    @discardableResult
    func validate() -> Bool {
        currentError = currentPassword.isEmpty ? "Enter your current password" : nil

        if newPassword.count < AuthValidation.minimumPasswordLength
            || !newPassword.contains(where: \.isNumber) {
            newError = Self.rule
        } else if newPassword == currentPassword {
            newError = "Choose a different password from your current one"
        } else {
            newError = nil
        }

        if confirmPassword.isEmpty {
            confirmError = "Re-enter your new password"
        } else if confirmPassword != newPassword {
            confirmError = "Passwords don't match"
        } else {
            confirmError = nil
        }

        let isValid = currentError == nil && newError == nil && confirmError == nil
        banner = isValid ? nil : .fixFields
        return isValid
    }

    /// Changes the password in Firebase. Returns true when the screen can close.
    func update(using session: SessionStore) async -> Bool {
        guard validate(), !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }

        do {
            try await session.changePassword(current: currentPassword, new: newPassword)
            return true
        } catch {
            let problem = AuthProblem(error)
            if problem.isWrongCredentials {
                currentError = "Current password is incorrect"
                banner = .fixFields
            } else if problem.field == .password {
                newError = problem.message
                banner = .fixFields
            } else {
                banner = Banner(kind: .error, title: "Couldn't change password", message: problem.message)
            }
            return false
        }
    }
}
