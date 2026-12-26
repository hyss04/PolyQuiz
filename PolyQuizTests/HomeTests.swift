//
//  HomeTests.swift
//  PolyQuizTests — Yusuf (202305253), Home screen
//

import Foundation
import Testing
@testable import PolyQuiz

struct StreakTests {
    let today = TestData.day("2026-12-13 18:00")
    let calendar = Calendar(identifier: .gregorian)

    @Test func noGamesNoStreak() {
        #expect(Streak.days(playedOn: [], today: today, calendar: calendar) == 0)
    }

    @Test func threeDaysInARow() {
        let dates = ["2026-12-13 09:00", "2026-12-12 20:00", "2026-12-11 07:30"].map(TestData.day)
        #expect(Streak.days(playedOn: dates, today: today, calendar: calendar) == 3)
    }

    @Test func notPlayedYetTodayKeepsYesterdaysStreak() {
        let dates = ["2026-12-12 20:00", "2026-12-11 07:30"].map(TestData.day)
        #expect(Streak.days(playedOn: dates, today: today, calendar: calendar) == 2)
    }

    @Test func aMissedDayBreaksTheStreak() {
        let dates = ["2026-12-13 09:00", "2026-12-11 07:30", "2026-12-10 07:30"].map(TestData.day)
        #expect(Streak.days(playedOn: dates, today: today, calendar: calendar) == 1)
    }

    @Test func severalGamesOnOneDayCountOnce() {
        let dates = ["2026-12-13 09:00", "2026-12-13 10:00", "2026-12-13 11:00"].map(TestData.day)
        #expect(Streak.days(playedOn: dates, today: today, calendar: calendar) == 1)
    }
}

struct HomeTests {
    @Test func greetingUsesTheFirstName() {
        #expect(HomeViewModel.greeting(for: "Yusuf Ahmed") == "Hi, Yusuf")
        #expect(HomeViewModel.greeting(for: "Noor") == "Hi, Noor")
        #expect(HomeViewModel.greeting(for: "") == "Hi!")
    }

    @Test func dailyCategoryComesFromFavourites() {
        let favourites = ["Bahrain", "Science"]
        for offset in 0..<10 {
            let date = Calendar.current.date(byAdding: .day, value: offset, to: .now)!
            #expect(favourites.contains(HomeViewModel.dailyCategory(favourites: favourites, on: date)))
        }
    }

    @Test func dailyCategoryIsTheSameAllDayAndChangesTomorrow() {
        let morning = TestData.day("2026-12-13 08:00")
        let evening = TestData.day("2026-12-13 22:00")
        let tomorrow = TestData.day("2026-12-14 08:00")
        let pick = { HomeViewModel.dailyCategory(favourites: [], on: $0) }
        #expect(pick(morning) == pick(evening))
        #expect(pick(morning) != pick(tomorrow))
    }

    @Test func everyCategoryHasAnIcon() {
        for category in QuizCategory.all {
            #expect(CategoryIcon.name(for: category) != "questionmark.circle")
        }
    }
}

/// What Home and Profile ask Practice to open.
struct PracticeRequestTests {
    let day = TestData.day("2026-12-26 10:00")

    @Test func playNowStartsTodaysCategoryWithFiveQuestions() {
        let request = PracticeRequest.dailyChallenge(favourites: ["Science"], hasPlayedToday: false, on: day)
        #expect(request.category == "Science")
        #expect(request.questionCount == 5)
        #expect(request.startsNow)
    }

    @Test func playNowOpensTheCategoryShownOnTheCard() {
        let shown = HomeViewModel.dailyCategory(favourites: [], on: day)
        #expect(PracticeRequest.dailyChallenge(favourites: [], hasPlayedToday: false, on: day).category == shown)
    }

    @Test func practiceMoreOnlySelectsTheCategory() {
        let request = PracticeRequest.dailyChallenge(favourites: ["Science"], hasPlayedToday: true, on: day)
        #expect(request.category == "Science")
        #expect(request.questionCount == nil)
        #expect(!request.startsNow)
    }

    @Test func theSameCategoryTwiceIsTwoRequests() {
        #expect(PracticeRequest.category("Bahrain") != PracticeRequest.category("Bahrain"))
    }
}
