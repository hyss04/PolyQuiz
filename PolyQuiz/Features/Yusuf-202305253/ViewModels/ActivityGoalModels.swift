//
//  ActivityGoalModels.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  Activity calendar (My Progress) and the weekly goal (Profile + Settings). Pure logic.
//

import Foundation

/// One day in the activity calendar.
struct CalendarDay: Identifiable, Hashable {
    let date: Date
    let games: Int
    var id: Date { date }

    /// 0 = no games, 1 = one, 2 = two, 3 = three or more (how strong the colour is).
    var level: Int { min(games, 3) }
}

/// Works out the month grid and the games of each day.
enum ActivityCalendar {
    /// The days of `month`, with nil for the empty cells before day 1 so the grid
    /// starts on the right weekday.
    static func days(in month: Date, results: [GameResult], calendar: Calendar = .current) -> [CalendarDay?] {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        let first = interval.start
        let blanks = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let perDay = Dictionary(grouping: results) { calendar.startOfDay(for: $0.playedAt) }.mapValues(\.count)

        let days: [CalendarDay?] = (0..<count).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: first).map {
                CalendarDay(date: $0, games: perDay[$0] ?? 0)
            }
        }
        return Array(repeating: nil, count: blanks) + days
    }

    /// Short weekday names starting on the calendar's first weekday ("M T W …" or "S M T …").
    static func weekdaySymbols(calendar: Calendar = .current) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    /// Games played on one day, newest first.
    static func games(on day: Date, in results: [GameResult], calendar: Calendar = .current) -> [GameResult] {
        results.filter { calendar.isDate($0.playedAt, inSameDayAs: day) }.sorted { $0.playedAt > $1.playedAt }
    }

    /// Days in `month` with at least one game.
    static func activeDays(in month: Date, results: [GameResult], calendar: Calendar = .current) -> Int {
        days(in: month, results: results, calendar: calendar).compactMap { $0 }.filter { $0.games > 0 }.count
    }
}

/// A target number of games each week (saved on the device; 0 = off).
enum WeeklyGoal {
    static let key = "weeklyGoal"
    static let options = [0, 3, 5, 7, 10, 15, 20]

    static var current: Int { UserDefaults.standard.integer(forKey: key) }

    static func title(for goal: Int) -> String {
        goal == 0 ? "Off" : "\(goal) games"
    }

    /// Games played in the current week (the week starts on the calendar's first weekday).
    static func gamesThisWeek(_ results: [GameResult], now: Date = .now, calendar: Calendar = .current) -> Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return results.filter { week.contains($0.playedAt) }.count
    }

    /// 0…1 for the progress ring.
    static func fraction(played: Int, goal: Int) -> Double {
        goal > 0 ? min(Double(played) / Double(goal), 1) : 0
    }

    static func message(played: Int, goal: Int) -> String {
        if played >= goal { return "Goal reached this week" }
        let left = goal - played
        return left == 1 ? "1 more game to reach your goal" : "\(left) more games to reach your goal"
    }
}
