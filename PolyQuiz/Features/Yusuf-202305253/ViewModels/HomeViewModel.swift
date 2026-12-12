//
//  HomeViewModel.swift
//  PolyQuiz
//
//  Home screen (Figma 2:196) — Yusuf (202305253)
//  Greeting, daily challenge with a streak, unread notifications.
//

import Foundation
import Observation

/// State of the Home tab (MVVM). Everything shown comes from the player's own data in Firestore.
@Observable
final class HomeViewModel {
    private(set) var results: [GameResult] = []
    private(set) var unreadCount = 0
    private(set) var hasLoaded = false
    var banner: Banner?

    private let service = ProfileService()

    /// Number of questions in the daily challenge (as in the Figma).
    static let dailyQuestionCount = 5

    func load(for user: User) async {
        do {
            async let games = service.loadResults(for: user)
            async let notifications = service.loadNotifications(for: user.id)
            results = try await games
            unreadCount = try await notifications.filter { !$0.isRead }.count
        } catch {
            banner = Banner(kind: .error, title: "Couldn't load your home",
                            message: "Check your connection and pull down to try again.")
        }
        hasLoaded = true
    }

    /// Live games (for the streak) while Home is open.
    func watchResults(for user: User) async {
        do {
            for try await updated in service.resultsUpdates(for: user.id) {
                results = updated
                hasLoaded = true
                // A game was played (or loaded): plan the daily reminders again.
                await ReminderService.shared.reschedule(results: updated, favourites: user.favouriteCategories)
                // Keep the summary other players see on the public profile up to date.
                await PublicStatsSync.publish(updated, for: user.id)
                WidgetBridge.update(for: user, results: updated)
            }
        } catch {}
    }

    /// Live unread count for the red dot on the bell.
    func watchNotifications(for uid: String) async {
        do {
            for try await updated in service.notificationsUpdates(for: uid) {
                unreadCount = updated.filter { !$0.isRead }.count
            }
        } catch {}
    }

    // MARK: Greeting

    /// "Hi, Yusuf" — the first word of the name.
    static func greeting(for name: String) -> String {
        let first = name.split(separator: " ").first.map(String.init) ?? name
        return first.isEmpty ? "Hi!" : "Hi, \(first)"
    }

    // MARK: Daily challenge

    var streak: Int { Streak.days(playedOn: results.map(\.playedAt)) }

    var hasPlayedToday: Bool {
        results.contains { Calendar.current.isDateInToday($0.playedAt) }
    }

    /// "5 questions · 3-day streak", or an invitation to start one.
    var challengeSubtitle: String {
        let questions = "\(Self.dailyQuestionCount) questions"
        switch streak {
        case 0:  return "\(questions) · start a streak today"
        case 1:  return "\(questions) · 1-day streak"
        default: return "\(questions) · \(streak)-day streak"
        }
    }

    /// Today's category: picked from the player's favourites (or all categories),
    /// the same for the whole day and a different one tomorrow.
    static func dailyCategory(favourites: [String], on date: Date = .now,
                              calendar: Calendar = .current) -> String {
        let pool = favourites.isEmpty ? QuizCategory.all : favourites
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return pool[day % pool.count]
    }
}

/// Works out a daily streak: how many days in a row (ending today) the player has played.
/// If they haven't played yet today, yesterday still counts, so the streak isn't lost
/// until the day is over.
enum Streak {
    static func days(playedOn dates: [Date], today: Date = .now, calendar: Calendar = .current) -> Int {
        let playedDays = Set(dates.map { calendar.startOfDay(for: $0) })
        var day = calendar.startOfDay(for: today)
        if !playedDays.contains(day) {
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        var count = 0
        while playedDays.contains(day) {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }

    /// The longest run of days in a row the player has ever played.
    static func best(playedOn dates: [Date], calendar: Calendar = .current) -> Int {
        let days = Set(dates.map { calendar.startOfDay(for: $0) }).sorted()
        var best = 0
        var run = 0
        var previous: Date?
        for day in days {
            if let previous, calendar.date(byAdding: .day, value: 1, to: previous) == day {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        return best
    }
}

/// Icon for each quiz category (SF Symbols), used on Home.
enum CategoryIcon {
    static func name(for category: String) -> String {
        switch category {
        case "Reasoning":         "brain"
        case "Memory":            "book"
        case "Language":          "globe"
        case "General Knowledge": "lightbulb"
        case "Bahrain":           "mappin.and.ellipse"
        case "Science":           "flask"
        default:                  "questionmark.circle"
        }
    }
}
