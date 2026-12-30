//
//  DailyStreak.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 28/12/2026.
//
//  Pure value type (no UI, easy to unit-test): which days the player
//  finished the Daily Challenge, and what that means for the streak.
//  Later this can be loaded from / saved to Firestore.
//

import Foundation

/// The days on which the daily challenge was done.
struct DailyStreak: Equatable {
    /// Each entry is the start of a calendar day.
    private(set) var completedDays: Set<Date> = []
    private(set) var bestStreak: Int = 0

    init(completedDays: Set<Date> = [], bestStreak: Int = 0) {
        self.completedDays = completedDays
        self.bestStreak = bestStreak
    }

    // MARK: Read

    func hasCompleted(on date: Date, calendar: Calendar = .current) -> Bool {
        completedDays.contains(calendar.startOfDay(for: date))
    }

    /// Consecutive days ending today (if today is done) or yesterday.
    /// A streak stays alive until the end of the day after the last completion.
    func currentStreak(asOf now: Date, calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: now)
        var cursor: Date
        if completedDays.contains(today) {
            cursor = today
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: today) {
            cursor = yesterday
        } else {
            return 0
        }

        var count = 0
        while completedDays.contains(cursor) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }

    /// Monday to Sunday of the current week: true = completed that day.
    func weekCompletion(asOf now: Date, calendar: Calendar = .current) -> [Bool] {
        var weekCalendar = calendar
        weekCalendar.firstWeekday = 2 // Monday, as in the designs

        guard let week = weekCalendar.dateInterval(of: .weekOfYear, for: now) else {
            return Array(repeating: false, count: 7)
        }
        return (0..<7).map { offset in
            guard let day = weekCalendar.date(byAdding: .day, value: offset, to: week.start) else { return false }
            return completedDays.contains(weekCalendar.startOfDay(for: day))
        }
    }

    // MARK: Write

    /// Records today as done. Returns false if it was already done
    /// (the challenge can only be played once a day).
    @discardableResult
    mutating func markCompleted(on now: Date, calendar: Calendar = .current) -> Bool {
        let today = calendar.startOfDay(for: now)
        guard !completedDays.contains(today) else { return false }
        completedDays.insert(today)
        bestStreak = max(bestStreak, currentStreak(asOf: now, calendar: calendar))
        return true
    }

    // MARK: Sample data

    /// Placeholder history: the three days before today are done, so the
    /// Daily Challenge shows "Day 3 streak" and completing it makes 4.
    static func sample(asOf now: Date, calendar: Calendar = .current) -> DailyStreak {
        let today = calendar.startOfDay(for: now)
        var days = Set<Date>()
        for offset in 1...3 {
            if let day = calendar.date(byAdding: .day, value: -offset, to: today) {
                days.insert(day)
            }
        }
        return DailyStreak(completedDays: days, bestStreak: 3)
    }
}
