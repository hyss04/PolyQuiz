//
//  ReminderService.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  The daily streak reminder behind the Notifications switch in Settings.
//  Local notifications (UserNotifications): no server, nothing leaves the phone.
//

import Foundation
import UserNotifications

/// One reminder the app will show.
struct PlannedReminder: Equatable {
    let date: Date
    let title: String
    let body: String
}

/// Works out which reminders to schedule (pure logic, so it can be unit tested).
/// A reminder is planned for each of the next `days` days at the chosen time,
/// except today when the player has already played or the time has passed.
enum ReminderPlanner {
    /// The reminders for the next days. Skips today if the player already played.
    static func plan(now: Date, hour: Int, minute: Int, playedToday: Bool, streak: Int,
                     favourites: [String], weekly: (played: Int, goal: Int)? = nil,
                     days: Int = 7, calendar: Calendar = .current) -> [PlannedReminder] {
        (0..<days).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
            else { return nil }
            if offset == 0 && (playedToday || date <= now) { return nil }

            let category = HomeViewModel.dailyCategory(favourites: favourites, on: date, calendar: calendar)
            var body = "Today's challenge: \(category) · \(HomeViewModel.dailyQuestionCount) questions."
            // Today's reminder also says how the weekly goal is going (only today's count is known).
            if offset == 0, let weekly, weekly.goal > 0, weekly.played < weekly.goal {
                body += " \(weekly.played) of \(weekly.goal) games this week."
            }
            // Only today's reminder can know the streak for sure.
            let title: String
            if offset == 0 && streak > 0 {
                title = "Keep your \(streak)-day streak alive"
            } else {
                title = "Your daily challenge is ready"
            }
            return PlannedReminder(date: date, title: title, body: body)
        }
    }
}

/// Schedules the reminders with iOS. Also shows them while the app is open
/// (iOS hides notifications from the app in front unless its delegate says otherwise).
final class ReminderService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderService()
    private let center = UNUserNotificationCenter.current()
    private static let idPrefix = "polyquiz.daily."

    static let hourKey = "reminderHour"
    static let minuteKey = "reminderMinute"

    /// Called once after login.
    func activate() {
        center.delegate = self
    }

    var isEnabled: Bool {
        UserDefaults.standard.object(forKey: AppPreferences.notificationsKey) as? Bool ?? true
    }

    /// The chosen time (default 6:00 pm).
    var time: (hour: Int, minute: Int) {
        let defaults = UserDefaults.standard
        let hour = defaults.object(forKey: Self.hourKey) as? Int ?? 18
        let minute = defaults.object(forKey: Self.minuteKey) as? Int ?? 0
        return (hour, minute)
    }

    /// Asks iOS for permission the first time. Returns false if the player said no.
    func requestPermission() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        default:
            return false
        }
    }

    var isDenied: Bool {
        get async { await center.notificationSettings().authorizationStatus == .denied }
    }

    // The latest games, so Settings can reschedule without loading them again.
    private var lastResults: [GameResult] = []
    private var lastFavourites: [String] = []

    /// Replaces the planned reminders (called when games change and when Settings change).
    func reschedule(results: [GameResult], favourites: [String]) async {
        lastResults = results
        lastFavourites = favourites
        await removeAll()
        guard isEnabled, await requestPermission() else { return }

        let reminders = ReminderPlanner.plan(
            now: .now, hour: time.hour, minute: time.minute,
            playedToday: results.contains { Calendar.current.isDateInToday($0.playedAt) },
            streak: Streak.days(playedOn: results.map(\.playedAt)),
            favourites: favourites,
            weekly: (WeeklyGoal.gamesThisWeek(results), WeeklyGoal.current))
        for (index, reminder) in reminders.enumerated() {
            try? await add(reminder, id: Self.idPrefix + "\(index)",
                           trigger: UNCalendarNotificationTrigger(
                               dateMatching: Calendar.current.dateComponents(
                                   [.year, .month, .day, .hour, .minute], from: reminder.date),
                               repeats: false))
        }
    }

    func rescheduleWithLatest() async {
        await reschedule(results: lastResults, favourites: lastFavourites)
    }

    func removeAll() async {
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers:
            pending.map(\.identifier).filter { $0.hasPrefix(Self.idPrefix) })
    }

    #if DEBUG
    /// Debug builds: shows a reminder after 5 seconds, so it can be demonstrated.
    func sendTest(streak: Int, favourites: [String]) async {
        guard await requestPermission() else { return }
        let reminder = ReminderPlanner.plan(now: .now.addingTimeInterval(-60), hour: 23, minute: 59,
                                            playedToday: false, streak: max(streak, 3),
                                            favourites: favourites, days: 1).first
        guard let reminder else { return }
        try? await add(reminder, id: "polyquiz.test",
                       trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false))
    }
    #endif

    private func add(_ reminder: PlannedReminder, id: String, trigger: UNNotificationTrigger) async throws {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    // Show the banner even when PolyQuiz is open.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
