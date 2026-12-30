//
//  WidgetBridge.swift
//  PolyQuiz
//
//  Home Screen widget — Yusuf (202305253)
//  Tells the widget the latest streak and challenge (App Group), then asks iOS to redraw it.
//

import Foundation
import WidgetKit

/// Sends the streak and today's category to the widget.
enum WidgetBridge {
    /// Works out what the widget shows (pure, so it can be tested).
    static func snapshot(for user: User, results: [GameResult], now: Date = .now,
                         calendar: Calendar = .current) -> WidgetSnapshot {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
        return WidgetSnapshot(
            name: user.name.split(separator: " ").first.map(String.init) ?? user.name,
            streak: Streak.days(playedOn: results.map(\.playedAt), today: now, calendar: calendar),
            playedToday: results.contains { calendar.isDate($0.playedAt, inSameDayAs: now) },
            day: now,
            todayCategory: HomeViewModel.dailyCategory(favourites: user.favouriteCategories, on: now,
                                                       calendar: calendar),
            tomorrowCategory: HomeViewModel.dailyCategory(favourites: user.favouriteCategories, on: tomorrow,
                                                          calendar: calendar),
            questionCount: HomeViewModel.dailyQuestionCount)
    }

    private static var lastSaved: WidgetSnapshot?

    static func update(for user: User, results: [GameResult]) {
        let snapshot = snapshot(for: user, results: results)
        guard snapshot != lastSaved else { return }
        snapshot.save()
        lastSaved = snapshot
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// After logging out or deleting the account, the widget must not show the old player.
    static func clear() {
        WidgetSnapshot.clear()
        lastSaved = nil
        WidgetCenter.shared.reloadAllTimelines()
    }
}
