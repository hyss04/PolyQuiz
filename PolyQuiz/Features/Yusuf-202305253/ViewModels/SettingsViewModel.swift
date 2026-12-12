//
//  SettingsViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//

import Foundation
import Observation

/// State of the Settings screen and its "Delete account?" sheet (MVVM).
/// The two switches are device preferences, so they are kept in UserDefaults.
@Observable
final class SettingsViewModel {
    var notificationsOn: Bool {
        didSet { UserDefaults.standard.set(notificationsOn, forKey: AppPreferences.notificationsKey) }
    }
    var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: AppPreferences.languageKey) }
    }
    var banner: Banner?

    // Delete account sheet
    var isDeleteSheetShown = false
    var deletePassword = "" { didSet { if deletePassword != oldValue { deleteError = nil } } }
    var isDeletePasswordVisible = false
    var deleteError: String?
    var isDeleting = false

    // Email verification
    var isSendingVerification = false

    // Change email sheet
    var isChangeEmailShown = false
    var newEmail = "" { didSet { if newEmail != oldValue { newEmailError = nil } } }
    var emailPassword = "" { didSet { if emailPassword != oldValue { emailPasswordError = nil } } }
    var isEmailPasswordVisible = false
    var newEmailError: String?
    var emailPasswordError: String?
    var isChangingEmail = false
    /// Set when the link was sent; the sheet then shows "Check your inbox".
    private(set) var emailLinkSentTo: String?

    init() {
        let defaults = UserDefaults.standard
        notificationsOn = defaults.object(forKey: AppPreferences.notificationsKey) as? Bool ?? true
        language = defaults.string(forKey: AppPreferences.languageKey)
            .flatMap(AppLanguage.init(rawValue:)) ?? .english
    }

    /// Re-reads the language in case Edit Profile changed it.
    func refresh() {
        let saved = UserDefaults.standard.string(forKey: AppPreferences.languageKey)
            .flatMap(AppLanguage.init(rawValue:)) ?? .english
        if saved != language { language = saved }
    }

    func sendVerification(using session: SessionStore) async {
        guard !isSendingVerification else { return }
        isSendingVerification = true
        defer { isSendingVerification = false }
        do {
            try await session.sendVerificationEmail()
            banner = Banner(kind: .success, title: "Link sent",
                            message: "Open the email we sent you, then come back here.")
        } catch {
            banner = Banner(kind: .error, title: "Couldn't send the link", message: AuthProblem(error).message)
        }
    }

    func askToChangeEmail() {
        newEmail = ""
        emailPassword = ""
        newEmailError = nil
        emailPasswordError = nil
        emailLinkSentTo = nil
        isChangeEmailShown = true
    }

    /// Checks the form, then asks Firebase to email a confirmation link to the new address.
    func changeEmail(using session: SessionStore) async {
        guard !isChangingEmail else { return }
        let email = newEmail.trimmingCharacters(in: .whitespaces)
        newEmailError = AuthValidation.emailError(for: email)
        if newEmailError == nil, email.lowercased() == session.user?.email.lowercased() {
            newEmailError = "That's already your email"
        }
        emailPasswordError = emailPassword.isEmpty ? "Enter your password to confirm" : nil
        guard newEmailError == nil, emailPasswordError == nil else { return }

        isChangingEmail = true
        defer { isChangingEmail = false }
        do {
            try await session.changeEmail(to: email, password: emailPassword)
            emailLinkSentTo = email
        } catch {
            let problem = AuthProblem(error)
            if problem.isWrongCredentials {
                emailPasswordError = "Incorrect password"
            } else {
                newEmailError = problem.message
            }
        }
    }

    func askToDelete() {
        deletePassword = ""
        deleteError = nil
        isDeleteSheetShown = true
    }

    /// Deletes the account. On success the session signs out and ContentView shows Welcome.
    func deleteAccount(using session: SessionStore) async {
        guard !isDeleting else { return }
        guard !deletePassword.isEmpty else {
            deleteError = "Enter your password to confirm"
            return
        }
        isDeleting = true
        defer { isDeleting = false }

        do {
            try await session.deleteAccount(password: deletePassword)
            isDeleteSheetShown = false
        } catch {
            let problem = AuthProblem(error)
            deleteError = problem.isWrongCredentials ? "Incorrect password" : problem.message
        }
    }
}
