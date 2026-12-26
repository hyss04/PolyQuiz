//
//  ProfileStatsTests.swift
//  PolyQuizTests — Yusuf (202305253), Feature 2
//

import Foundation
import Testing
@testable import PolyQuiz

struct ProfileStatsTests {
    @Test func emptyProfileShowsDashes() {
        let profile = ProfileViewModel()
        profile.show([])
        #expect(profile.gamesPlayed == 0)
        #expect(profile.winRateText == "–")
        #expect(profile.averageScoreText == "–")
        #expect(profile.badges.allSatisfy { !$0.isEarned })
    }

    @Test func winRateIgnoresPracticeGames() {
        let profile = ProfileViewModel()
        profile.show([
            TestData.game(score: 8, place: 1),
            TestData.game(score: 5, place: 3),
            TestData.game(score: 9),               // practice: no place
        ])
        #expect(profile.gamesPlayed == 3)
        #expect(profile.winRateText.hasPrefix("50"))
    }

    @Test func averageScoreIsOutOfTen() {
        let profile = ProfileViewModel()
        profile.show([TestData.game(score: 8), TestData.game(score: 6)])
        #expect(profile.averageScoreText == 7.0.formatted(.number.precision(.fractionLength(1))))
    }

    @Test func badgesComeFromTheGames() {
        let profile = ProfileViewModel()
        profile.show([TestData.game(score: 10, place: 2)])
        let earned = Dictionary(uniqueKeysWithValues: profile.badges.map { ($0.title, $0.isEarned) })
        #expect(earned["First game"] == true)
        #expect(earned["First win"] == false)
        #expect(earned["Perfect score"] == true)
        #expect(earned["10 games"] == false)
    }

    @Test func historyShowsFiveNewest() {
        let profile = ProfileViewModel()
        profile.show((0..<8).map { TestData.game(score: $0, daysAgo: $0) })
        #expect(profile.recentResults.count == 5)
    }

    @Test(arguments: [(1, "1st"), (2, "2nd"), (3, "3rd"), (4, "4th"),
                      (11, "11th"), (12, "12th"), (13, "13th"), (21, "21st"), (22, "22nd")])
    func placeText(place: Int, expected: String) {
        #expect(TestData.game(score: 1, place: place).placeText == expected)
    }

    @Test func accuracyHandlesZeroQuestions() {
        #expect(TestData.game(score: 0, total: 0).accuracy == 0)
        #expect(TestData.game(score: 3, total: 4).accuracy == 0.75)
    }
}

struct ProgressTests {
    @Test func periodsHaveTheRightNumberOfBars() {
        let progress = ProgressViewModel(results: [TestData.game(score: 7)])
        progress.period = .week
        #expect(progress.bars.count == 7)
        #expect(progress.bars.last?.isCurrent == true)
        progress.period = .month
        #expect(progress.bars.count == 4)
        progress.period = .allTime
        #expect(progress.bars.count == 6)
    }

    @Test func todaysBarHasTodaysAccuracy() {
        let progress = ProgressViewModel(results: [TestData.game(score: 6), TestData.game(score: 8)])
        #expect(progress.bars.last?.accuracy == 0.7)
        #expect(progress.bars.first?.accuracy == nil)       // no game 6 days ago
    }

    @Test func weekLeavesOutOlderGames() {
        let progress = ProgressViewModel(results: [TestData.game(score: 9, daysAgo: 1),
                                                   TestData.game(score: 1, daysAgo: 20)])
        progress.period = .week
        #expect(progress.resultsInPeriod.count == 1)
        progress.period = .allTime
        #expect(progress.resultsInPeriod.count == 2)
    }

    @Test func categoriesSortedBestFirst() {
        let progress = ProgressViewModel(results: [
            TestData.game("Memory", score: 4),
            TestData.game("Science", score: 9),
            TestData.game("Bahrain", score: 6),
        ])
        #expect(progress.categoryScores.map(\.name) == ["Science", "Bahrain", "Memory"])
        #expect(progress.strongest?.name == "Science")
        #expect(progress.needsWork?.name == "Memory")
    }

    @Test func labelsOnlyWithTwoCategories() {
        let progress = ProgressViewModel(results: [TestData.game("Memory", score: 4)])
        #expect(progress.strongest == nil)
        #expect(progress.needsWork == nil)
    }

    @Test func oneDayIsNotPlural() {
        #expect(ProfileViewModel.daysText(0) == "0 days")
        #expect(ProfileViewModel.daysText(1) == "1 day")
        #expect(ProfileViewModel.daysText(2) == "2 days")
    }
}

struct NotificationsTests {
    @Test func unreadFilter() {
        let viewModel = NotificationsViewModel()
        viewModel.show([
            AppNotification(kind: .badge, title: "A", message: ""),
            AppNotification(kind: .weekly, title: "B", message: "", isRead: true),
        ])
        #expect(viewModel.unreadCount == 1)
        viewModel.filter = .unread
        #expect(viewModel.shown.map(\.title) == ["A"])
        viewModel.filter = .all
        #expect(viewModel.shown.count == 2)
    }
}
