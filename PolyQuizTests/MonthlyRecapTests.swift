//
//  MonthlyRecapTests.swift
//  PolyQuizTests — Yusuf (202305253)
//  The monthly recap on the Profile ("Your December").
//

import Foundation
import Testing
@testable import PolyQuiz

private func game(_ category: String, _ day: String, score: Int, total: Int = 10, place: Int? = nil) -> GameResult {
    GameResult(category: category, difficulty: "Easy", score: score, total: total, place: place,
               playedAt: TestData.day(day))
}

struct MonthlyRecapTests {
    let calendar = Calendar(identifier: .gregorian)
    let december = TestData.day("2026-12-10 12:00")

    @Test func countsOnlyTheChosenMonth() {
        let results = [
            game("Science", "2026-12-01 09:00", score: 8),
            game("Memory", "2026-12-03 09:00", score: 6, place: 1),
            game("Science", "2026-11-20 09:00", score: 4),          // November: not counted
        ]
        let recap = MonthlyRecap.make(for: december, results: results, calendar: calendar)
        #expect(recap.games == 2)
        #expect(recap.questions == 20)
        #expect(recap.correct == 14)
        #expect(recap.accuracyText == "70%")
        #expect(recap.wins == 1)
        #expect(recap.winRateText == "100%")          // only ranked games count for the win rate
        #expect(recap.results.map(\.category) == ["Memory", "Science"])   // newest first
    }

    @Test func comparesWithTheMonthBefore() {
        let results = [
            game("Science", "2026-12-01 09:00", score: 9),
            game("Science", "2026-12-02 09:00", score: 9),
            game("Science", "2026-12-03 09:00", score: 9),
            game("Science", "2026-11-20 09:00", score: 6),
        ]
        let recap = MonthlyRecap.make(for: december, results: results, calendar: calendar)
        #expect(recap.previousGames == 1)
        #expect(recap.gamesChangeText == "+2 games")
        #expect(recap.accuracyChangeText == "+30% accuracy")
        #expect(recap.headline == "Your accuracy went up. Great progress!")
    }

    @Test func noComparisonWhenTheMonthBeforeWasEmpty() {
        let recap = MonthlyRecap.make(for: december, results: [game("Science", "2026-12-01 09:00", score: 5)],
                                      calendar: calendar)
        #expect(recap.gamesChangeText == nil)
        #expect(recap.accuracyChangeText == nil)
    }

    @Test func longestRunOfDaysInARow() {
        let results = [
            game("Science", "2026-12-01 09:00", score: 5),
            game("Science", "2026-12-02 09:00", score: 5),
            game("Science", "2026-12-02 18:00", score: 5),          // same day twice
            game("Science", "2026-12-03 09:00", score: 5),
            game("Science", "2026-12-07 09:00", score: 5),
        ]
        let recap = MonthlyRecap.make(for: december, results: results, calendar: calendar)
        #expect(recap.activeDays == 4)
        #expect(recap.longestRun == 3)
    }

    @Test func bestCategoryNeedsTwoGames() {
        let results = [
            game("Bahrain", "2026-12-01 09:00", score: 10),         // perfect, but only one game
            game("Science", "2026-12-02 09:00", score: 9),
            game("Science", "2026-12-03 09:00", score: 7),
            game("Memory", "2026-12-04 09:00", score: 5),
            game("Memory", "2026-12-05 09:00", score: 5),
            game("Memory", "2026-12-06 09:00", score: 5),
        ]
        let recap = MonthlyRecap.make(for: december, results: results, calendar: calendar)
        #expect(recap.bestCategory == "Science")
        #expect(recap.mostPlayed == "Memory")
        #expect(recap.bestGame?.category == "Bahrain")             // best single game can be any game
    }

    @Test func emptyMonth() {
        let recap = MonthlyRecap.make(for: december, results: [], calendar: calendar)
        #expect(recap.games == 0)
        #expect(recap.accuracyText == "–")
        #expect(recap.bestGame == nil)
        #expect(recap.headline == "No games yet this month.")
    }

    @Test func monthsListIsNewestFirstAndKeepsTheCurrentMonth() {
        let results = [game("Science", "2026-10-05 09:00", score: 5), game("Science", "2026-10-25 09:00", score: 5)]
        let months = MonthlyRecap.months(with: results, now: december, calendar: calendar)
        #expect(months == [TestData.day("2026-12-01 00:00"), TestData.day("2026-10-01 00:00")])
    }

    @Test func monthNameAddsTheYearOnlyForOtherYears() {
        let recap = MonthlyRecap.make(for: december, results: [], calendar: calendar)
        #expect(recap.monthName(now: december, calendar: calendar) == "December")
        #expect(recap.monthName(now: TestData.day("2027-02-01 09:00"), calendar: calendar) == "December 2026")
        #expect(recap.previousMonthName(now: december, calendar: calendar) == "November")
    }
}
