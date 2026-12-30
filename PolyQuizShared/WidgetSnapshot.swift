//
//  WidgetSnapshot.swift
//  PolyQuiz (shared by the app and the widget)
//
//  Home Screen widget — Yusuf (202305253)
//  What the app tells the widget: the streak and today's / tomorrow's challenge.
//  The app saves it in the App Group's UserDefaults; the widget only reads it.
//

import Foundation

/// What the app leaves for the widget. Both targets use this file.
nonisolated struct WidgetSnapshot: Codable, Equatable, Sendable {
    static let appGroup = "group.Polytechnic.PolyQuiz"
    static let key = "widgetSnapshot"

    var name: String
    var streak: Int                 // days in a row, counting today if played
    var playedToday: Bool
    var day: Date                   // the day this was saved
    var todayCategory: String
    var tomorrowCategory: String
    var questionCount: Int

    /// What the widget should show at `date` (the snapshot can be a day or more old).
    func entry(on date: Date, calendar: Calendar = .current) -> WidgetDay {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: day),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        switch days {
        case ...0:
            return WidgetDay(name: name, streak: streak, playedToday: playedToday,
                             category: todayCategory, questionCount: questionCount)
        case 1:
            // A new day: the streak is still alive only if they played yesterday.
            return WidgetDay(name: name, streak: playedToday ? streak : 0, playedToday: false,
                             category: tomorrowCategory, questionCount: questionCount)
        default:
            return WidgetDay(name: name, streak: 0, playedToday: false,
                             category: nil, questionCount: questionCount)
        }
    }

    // MARK: Saving and reading (App Group)

    static func load(from defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save(to defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) {
        defaults?.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    static func clear(in defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) {
        defaults?.removeObject(forKey: key)
    }
}

/// One day as the widget shows it.
nonisolated struct WidgetDay: Equatable, Sendable {
    var name: String
    var streak: Int
    var playedToday: Bool
    var category: String?           // nil: the app hasn't been opened for a while
    var questionCount: Int

    var streakText: String { streak == 1 ? "1 day" : "\(streak) days" }

    var message: String {
        if playedToday { return "Done for today" }
        if streak > 0 { return "Play today to keep it" }
        return "Start a streak today"
    }
}
