//
//  ReminderWidgetPublicProfileTests.swift
//  PolyQuizTests — Yusuf (202305253)
//  Daily reminder planning, public profile stats and the Home Screen widget data.
//

import Foundation
import Testing
@testable import PolyQuiz

struct ReminderPlannerTests {
    let now = TestData.day("2026-12-13 10:00")

    @Test func plansSevenDaysAtTheChosenTime() {
        let plan = ReminderPlanner.plan(now: now, hour: 18, minute: 30, playedToday: false, streak: 0,
                                        favourites: [])
        #expect(plan.count == 7)
        #expect(plan.first?.date == TestData.day("2026-12-13 18:30"))
        #expect(plan.last?.date == TestData.day("2026-12-19 18:30"))
    }

    @Test func skipsTodayWhenAlreadyPlayed() {
        let plan = ReminderPlanner.plan(now: now, hour: 18, minute: 0, playedToday: true, streak: 3,
                                        favourites: [])
        #expect(plan.count == 6)
        #expect(plan.first?.date == TestData.day("2026-12-14 18:00"))
    }

    @Test func skipsTodayWhenTheTimeHasPassed() {
        let plan = ReminderPlanner.plan(now: now, hour: 9, minute: 0, playedToday: false, streak: 0,
                                        favourites: [])
        #expect(plan.first?.date == TestData.day("2026-12-14 09:00"))
    }

    @Test func todaysReminderMentionsTheStreak() {
        let plan = ReminderPlanner.plan(now: now, hour: 18, minute: 0, playedToday: false, streak: 4,
                                        favourites: ["Bahrain"])
        #expect(plan[0].title == "Keep your 4-day streak alive")
        #expect(plan[0].body == "Today's challenge: Bahrain · 5 questions.")
        #expect(plan[1].title == "Your daily challenge is ready")
    }
}

struct PublicStatsTests {
    @Test func summarisesGames() {
        let results = [
            TestData.game("Science", score: 10, place: 1, daysAgo: 0),
            TestData.game("Science", score: 6, place: 3, daysAgo: 1),
            TestData.game("Memory", score: 5, daysAgo: 3),
        ]
        let stats = PublicStats(results: results)
        #expect(stats.games == 3)
        #expect(stats.rankedGames == 2)
        #expect(stats.wins == 1)
        #expect(stats.questions == 30)
        #expect(stats.correct == 21)
        #expect(stats.perfectGames == 1)
        #expect(stats.bestStreak == 2)
        #expect(stats.mostPlayed == "Science")
        #expect(stats.winRateText == "50%")
        #expect(stats.accuracyText == "70%")
        #expect(stats.averageScoreText == "7.0")
        #expect(stats.badges.map(\.isEarned) == [true, true, true, false])
    }

    @Test func emptyPlayerShowsDashes() {
        let stats = PublicStats(results: [])
        #expect(stats.winRateText == "–")
        #expect(stats.averageScoreText == "–")
        #expect(stats.accuracyText == "–")
        #expect(stats.badges.allSatisfy { !$0.isEarned })
    }

    @Test func matchesTheOwnProfileBadges() {
        let profile = ProfileViewModel()
        let results = (0..<10).map { TestData.game(score: 7, place: $0 == 0 ? 1 : 2, daysAgo: $0) }
        profile.show(results)
        #expect(profile.badges.map(\.isEarned) == PublicStats(results: results).badges.map(\.isEarned))
    }

    @Test func publicPlayerHasNoEmail() {
        let player = PublicPlayer(user: TestData.user(name: "sara ali", favourites: ["Bahrain"]), stats: nil)
        #expect(player.initial == "S")
        #expect(player.favouriteCategories == ["Bahrain"])
        #expect(!Mirror(reflecting: player).children.contains { $0.label == "email" })
    }
}

struct WidgetSnapshotTests {
    let now = TestData.day("2026-12-13 10:00")

    @Test func snapshotFromGames() {
        let user = TestData.user(name: "Yusuf Marhoon", favourites: ["Bahrain"])
        let results = [TestData.game(score: 7, daysAgo: 0)]
        let snapshot = WidgetBridge.snapshot(for: user, results: results, now: .now)
        #expect(snapshot.name == "Yusuf")
        #expect(snapshot.streak == 1)
        #expect(snapshot.playedToday)
        #expect(snapshot.todayCategory == "Bahrain")
        #expect(snapshot.questionCount == 5)
    }

    @Test func nextDayKeepsTheStreakOnlyIfPlayed() {
        var snapshot = WidgetSnapshot(name: "Yusuf", streak: 3, playedToday: true, day: now,
                                      todayCategory: "Memory", tomorrowCategory: "Science", questionCount: 5)
        let tomorrow = TestData.day("2026-12-14 08:00")
        #expect(snapshot.entry(on: now).category == "Memory")
        #expect(snapshot.entry(on: tomorrow) == WidgetDay(name: "Yusuf", streak: 3, playedToday: false,
                                                          category: "Science", questionCount: 5))
        snapshot.playedToday = false
        #expect(snapshot.entry(on: tomorrow).streak == 0)
        #expect(snapshot.entry(on: TestData.day("2026-12-16 08:00")).category == nil)
    }

    @Test func messages() {
        #expect(WidgetDay(name: "", streak: 2, playedToday: true, category: nil, questionCount: 5).message == "Done for today")
        #expect(WidgetDay(name: "", streak: 2, playedToday: false, category: nil, questionCount: 5).message == "Play today to keep it")
        #expect(WidgetDay(name: "", streak: 0, playedToday: false, category: nil, questionCount: 5).message == "Start a streak today")
        #expect(WidgetDay(name: "", streak: 1, playedToday: false, category: nil, questionCount: 5).streakText == "1 day")
    }

    @Test func savesAndLoadsThroughUserDefaults() throws {
        let defaults = try #require(UserDefaults(suiteName: "WidgetSnapshotTests"))
        defer { defaults.removePersistentDomain(forName: "WidgetSnapshotTests") }
        let snapshot = WidgetSnapshot(name: "Yusuf", streak: 2, playedToday: false, day: now,
                                      todayCategory: "Memory", tomorrowCategory: "Science", questionCount: 5)
        snapshot.save(to: defaults)
        #expect(WidgetSnapshot.load(from: defaults) == snapshot)
        WidgetSnapshot.clear(in: defaults)
        #expect(WidgetSnapshot.load(from: defaults) == nil)
    }
}
