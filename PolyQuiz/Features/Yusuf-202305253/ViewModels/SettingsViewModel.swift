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
        didSet {
            UserDefaults.standard.set(notificationsOn, forKey: AppPreferences.notificationsKey)
            if notificationsOn != oldValue { Task { await remindersChanged() } }
        }
    }
    /// When the daily reminder comes (only the hour and minute are used).
    var reminderTime: Date {
        didSet {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
            UserDefaults.standard.set(parts.hour, forKey: ReminderService.hourKey)
            UserDefaults.standard.set(parts.minute, forKey: ReminderService.minuteKey)
            if reminderTime != oldValue { Task { await remindersChanged() } }
        }
    }
    /// Light / dark mode for the whole app. `ContentView` reads the same key with `@AppStorage`,
    /// so changing it here switches every screen straight away.
    var appearance: AppAppearance {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: AppPreferences.appearanceKey) }
    }
    /// The player said no to notifications in iOS: show how to turn them on.
    private(set) var notificationsDenied = false
    var banner: Banner?

    /// Games per week to aim for (0 = off). Profile reads the same key with @AppStorage.
    var weeklyGoal: Int {
        didSet {
            UserDefaults.standard.set(weeklyGoal, forKey: WeeklyGoal.key)
            if weeklyGoal != oldValue { Task { await ReminderService.shared.rescheduleWithLatest() } }
        }
    }

    /// "Show my stats to other players" (stored with the public stats in Firestore).
    private(set) var statsPublic = true
    private(set) var isSavingPrivacy = false

    private(set) var isSavingRole = false

    /// "Ask to be a Quiz Creator / Challenge Host", or nil to take the request back.
    func requestRole(_ role: UserRole?, using session: SessionStore) async {
        isSavingRole = true
        defer { isSavingRole = false }
        do {
            try await session.requestRole(role)
            banner = role.map {
                Banner(kind: .success, title: "Request sent",
                       message: "An admin will review your \($0.title) request.")
            } ?? Banner(kind: .success, title: "Request cancelled", message: "Your role stays the same.")
        } catch {
            banner = Banner(kind: .error, title: "Request not sent", message: error.localizedDescription)
        }
    }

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
        weeklyGoal = UserDefaults.standard.integer(forKey: WeeklyGoal.key)
        appearance = AppAppearance.saved()
        let defaults = UserDefaults.standard
        notificationsOn = defaults.object(forKey: AppPreferences.notificationsKey) as? Bool ?? true
        let time = ReminderService.shared.time
        reminderTime = Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: .now) ?? .now
    }

    /// Switch or time changed: ask for permission if needed, then plan the reminders again.
    func remindersChanged() async {
        if notificationsOn {
            let allowed = await ReminderService.shared.requestPermission()
            notificationsDenied = !allowed
            if !allowed {
                banner = Banner(kind: .error, title: "Notifications are off for PolyQuiz",
                                message: "Turn them on in the iOS Settings app to get the daily reminder.")
            }
        } else {
            notificationsDenied = false
        }
        await ReminderService.shared.rescheduleWithLatest()
    }

    func loadPrivacy(for uid: String) async {
        statsPublic = await !PublicStatsSync.isHidden(uid)
    }

    /// Shows or hides my stats for other players. Goes back if saving fails.
    func setStatsPublic(_ isPublic: Bool, for uid: String) async {
        guard isPublic != statsPublic, !isSavingPrivacy else { return }
        statsPublic = isPublic
        isSavingPrivacy = true
        defer { isSavingPrivacy = false }
        do {
            try await PublicStatsSync.setHidden(!isPublic, for: uid)
        } catch {
            statsPublic = !isPublic
            banner = Banner(kind: .error, title: "Couldn't change your privacy",
                            message: "Check your connection and try again.")
        }
    }

    func checkPermission() async {
        notificationsDenied = notificationsOn ? await ReminderService.shared.isDenied : false
    }

    /// Sends the verification email again.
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
