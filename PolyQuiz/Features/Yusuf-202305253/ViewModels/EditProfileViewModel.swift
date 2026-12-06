//
//  EditProfileViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//

import Foundation
import Observation

/// State of the Edit Profile form (MVVM). Starts with a copy of the user's details.
@Observable
final class EditProfileViewModel {
    var username: String { didSet { if username != oldValue { usernameError = nil } } }
    var favourites: Set<String>
    var language: AppLanguage

    var usernameError: String?
    var banner: Banner?
    var isSaving = false

    init(user: User) {
        username = user.name
        favourites = Set(user.favouriteCategories)
        let saved = UserDefaults.standard.string(forKey: AppPreferences.languageKey)
        language = saved.flatMap(AppLanguage.init(rawValue:)) ?? .english
    }

    func toggle(_ category: String) {
        if favourites.contains(category) {
            favourites.remove(category)
        } else {
            favourites.insert(category)
        }
    }

    @discardableResult
    func validate() -> Bool {
        let name = username.trimmingCharacters(in: .whitespaces)
        if name.isEmpty {
            usernameError = "Enter a username"
        } else if name.count > 30 {
            usernameError = "Use 30 characters or fewer"
        } else {
            usernameError = nil
        }
        banner = usernameError == nil ? nil : .fixFields
        return usernameError == nil
    }

    /// Saves the changes. Returns true when the screen can close.
    func save(using session: SessionStore) async -> Bool {
        guard validate(), !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }

        // The language is a device preference, so it is kept on the phone, not in Firestore.
        UserDefaults.standard.set(language.rawValue, forKey: AppPreferences.languageKey)

        // Keep the categories in the same order as the list on screen.
        let ordered = QuizCategory.all.filter(favourites.contains)
        do {
            try await session.updateProfile(name: username.trimmingCharacters(in: .whitespaces),
                                            favouriteCategories: ordered)
            return true
        } catch {
            banner = Banner(kind: .error, title: "Couldn't save your changes",
                            message: AuthProblem(error).message)
            return false
        }
    }
}
