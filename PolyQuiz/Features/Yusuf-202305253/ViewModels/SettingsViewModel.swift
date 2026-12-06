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
