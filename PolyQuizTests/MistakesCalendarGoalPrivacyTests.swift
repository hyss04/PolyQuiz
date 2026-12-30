//
//  MistakesCalendarGoalPrivacyTests.swift
//  PolyQuizTests — Yusuf (202305253)
//  Review my mistakes, activity calendar, weekly goal and the privacy switch.
//

import Foundation
import Testing
@testable import PolyQuiz

private func game(_ category: String, playedAt: Date, answers: [(String, String, String)]) -> GameResult {
    GameResult(category: category, difficulty: "Easy", score: answers.filter { $0.1 == $0.2 }.count,
               total: answers.count, playedAt: playedAt,
               answers: answers.map { AnsweredQuestion(question: $0.0, yourAnswer: $0.1, correctAnswer: $0.2) })
}

struct MistakesTests {
    let older = TestData.day("2026-12-01 10:00")
    let newer = TestData.day("2026-12-05 10:00")

    @Test func onlyWrongAnswersAreListed() {
        let results = [game("Science", playedAt: older, answers: [("Q1", "A", "A"), ("Q2", "B", "C")])]
        let mistakes = MistakesViewModel.mistakes(from: results)
        #expect(mistakes.map(\.question) == ["Q2"])
        #expect(mistakes[0].category == "Science")
        #expect(!mistakes[0].isFixed)
    }

    @Test func aLaterCorrectAnswerMarksItFixed() {
        let results = [
            game("Science", playedAt: newer, answers: [(" q2 ", "C", "C")]),   // same question, other spacing/case
            game("Science", playedAt: older, answers: [("Q2", "B", "C")]),
        ]
        let mistakes = MistakesViewModel.mistakes(from: results)
        #expect(mistakes.count == 1)
        #expect(mistakes[0].isFixed)
        #expect(MistakesViewModel.toFixCount(results) == 0)
    }

    @Test func aRepeatedMissIsListedOnceWithTheLatestDate() {
        let results = [
            game("Memory", playedAt: older, answers: [("Q3", "X", "Y")]),
            game("Memory", playedAt: newer, answers: [("Q3", "Z", "Y")]),
        ]
        let mistakes = MistakesViewModel.mistakes(from: results)
        #expect(mistakes.count == 1)
        #expect(mistakes[0].yourAnswer == "Z")
        #expect(mistakes[0].playedAt == newer)
    }

    @Test func filterAndGroups() {
        let results = [
            game("Science", playedAt: newer, answers: [("Q1", "C", "C")]),
            game("Science", playedAt: older, answers: [("Q1", "B", "C"), ("Q2", "B", "C")]),
            game("Memory", playedAt: older, answers: [("Q3", "X", "Y")]),
        ]
        let viewModel = MistakesViewModel()
        #expect(viewModel.sections(results).map(\.category).sorted() == ["Memory", "Science"])
        #expect(viewModel.sections(results).flatMap(\.mistakes).count == 2)      // Q1 is fixed
        viewModel.filter = .all
        #expect(viewModel.sections(results).first?.category == "Science")         // biggest group first
        #expect(viewModel.sections(results).flatMap(\.mistakes).count == 3)
    }
}

struct ActivityCalendarTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 1        // Sunday first
        return calendar
    }

    @Test func monthStartsOnTheRightWeekday() {
        // 1 December 2026 is a Tuesday: two blanks (Sun, Mon) before it.
        let days = ActivityCalendar.days(in: TestData.day("2026-12-15 12:00"), results: [], calendar: calendar)
        #expect(days.prefix(2).allSatisfy { $0 == nil })
        #expect(days[2].map { calendar.component(.day, from: $0.date) } == 1)
        #expect(days.compactMap { $0 }.count == 31)
    }

    @Test func countsGamesPerDay() {
        let results = [
            game("Science", playedAt: TestData.day("2026-12-04 09:00"), answers: []),
            game("Memory", playedAt: TestData.day("2026-12-04 20:00"), answers: []),
            game("Memory", playedAt: TestData.day("2026-12-09 20:00"), answers: []),
        ]
        let days = ActivityCalendar.days(in: TestData.day("2026-12-01 12:00"), results: results, calendar: calendar)
            .compactMap { $0 }
        #expect(days[3].games == 2)
        #expect(days[3].level == 2)
        #expect(days[8].games == 1)
        #expect(ActivityCalendar.activeDays(in: TestData.day("2026-12-01 12:00"), results: results, calendar: calendar) == 2)
        #expect(ActivityCalendar.games(on: TestData.day("2026-12-04 00:00"), in: results, calendar: calendar).count == 2)
    }

    @Test func levelStopsAtThree() {
        #expect(CalendarDay(date: .now, games: 7).level == 3)
        #expect(CalendarDay(date: .now, games: 0).level == 0)
    }

    @Test func weekdayHeaderFollowsFirstWeekday() {
        var saturdayFirst = Calendar(identifier: .gregorian)
        saturdayFirst.locale = Locale(identifier: "en_US")
        saturdayFirst.firstWeekday = 7
        #expect(ActivityCalendar.weekdaySymbols(calendar: saturdayFirst) == ["S", "S", "M", "T", "W", "T", "F"])
    }
}

struct WeeklyGoalTests {
    @Test func countsOnlyThisWeek() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 1
        let now = TestData.day("2026-12-16 12:00")                  // Wednesday; week = 13–19 Dec
        let results = [
            game("Science", playedAt: TestData.day("2026-12-13 08:00"), answers: []),
            game("Science", playedAt: TestData.day("2026-12-16 08:00"), answers: []),
            game("Science", playedAt: TestData.day("2026-12-12 23:00"), answers: []),   // last week
        ]
        #expect(WeeklyGoal.gamesThisWeek(results, now: now, calendar: calendar) == 2)
    }

    @Test func fractionAndMessage() {
        #expect(WeeklyGoal.fraction(played: 5, goal: 10) == 0.5)
        #expect(WeeklyGoal.fraction(played: 12, goal: 10) == 1)
        #expect(WeeklyGoal.fraction(played: 3, goal: 0) == 0)
        #expect(WeeklyGoal.message(played: 9, goal: 10) == "1 more game to reach your goal")
        #expect(WeeklyGoal.message(played: 4, goal: 10) == "6 more games to reach your goal")
        #expect(WeeklyGoal.message(played: 10, goal: 10) == "Goal reached this week")
        #expect(WeeklyGoal.title(for: 0) == "Off")
        #expect(WeeklyGoal.title(for: 5) == "5 games")
    }

    @Test func todaysReminderMentionsTheGoal() {
        let plan = ReminderPlanner.plan(now: TestData.day("2026-12-13 10:00"), hour: 18, minute: 0,
                                        playedToday: false, streak: 0, favourites: ["Bahrain"],
                                        weekly: (played: 4, goal: 10))
        #expect(plan[0].body == "Today's challenge: Bahrain · 5 questions. 4 of 10 games this week.")
        #expect(!plan[1].body.contains("this week"))
    }
}

struct PrivacyTests {
    @Test func privateVersionKeepsOnlyBadgeLevelInfo() {
        let results = (0..<12).map { TestData.game("Science", score: $0 == 0 ? 10 : 6, place: $0 == 0 ? 1 : 2, daysAgo: $0) }
        let full = PublicStats(results: results)
        let hidden = full.privateVersion()
        #expect(hidden.isHidden)
        #expect(!full.isHidden)
        #expect(hidden.badges.map(\.isEarned) == full.badges.map(\.isEarned))
        #expect(hidden.questions == 0)
        #expect(hidden.correct == 0)
        #expect(hidden.bestStreak == 0)
        #expect(hidden.mostPlayed == nil)
        #expect(hidden.games == 10)
        #expect(hidden.wins == 1)
    }

    @Test func oldDocumentsWithoutTheFlagAreShown() throws {
        let data = try JSONEncoder().encode(PublicStats(results: [TestData.game(score: 5)]))
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "hidden")
        let decoded = try JSONDecoder().decode(PublicStats.self,
                                               from: JSONSerialization.data(withJSONObject: object))
        #expect(!decoded.isHidden)
        #expect(decoded.games == 1)
    }
}
