//
//  ProfileImprovementsTests.swift
//  PolyQuizTests — Yusuf (202305253), Feature 2 improvements (Sprint 3)
//

import Foundation
import Testing
import UIKit
@testable import PolyQuiz

struct HistoryTests {
    let games = [
        TestData.game("Science", score: 8, place: 1, daysAgo: 0),
        TestData.game("Bahrain", score: 5, place: 3, daysAgo: 1),
        TestData.game("Science", score: 6, daysAgo: 2),                // practice
        TestData.game("Memory", score: 9, place: 1, daysAgo: 40),
    ]

    @Test func noFiltersShowsEverything() {
        let history = HistoryViewModel()
        #expect(history.filtered(games).count == 4)
        #expect(history.isFiltering == false)
    }

    @Test func outcomeFilters() {
        let history = HistoryViewModel()
        history.outcome = .wins
        #expect(history.filtered(games).count == 2)
        history.outcome = .otherPlaces
        #expect(history.filtered(games).map(\.category) == ["Bahrain"])
        history.outcome = .practice
        #expect(history.filtered(games).count == 1)
    }

    @Test func categoryAndSearchCombine() {
        let history = HistoryViewModel()
        history.category = "Science"
        #expect(history.filtered(games).count == 2)
        history.outcome = .wins
        #expect(history.filtered(games).count == 1)
        history.clearFilters()
        history.searchText = "  bahr "
        #expect(history.filtered(games).map(\.category) == ["Bahrain"])
        #expect(history.isFiltering)
    }

    @Test func searchLooksInsideQuestions() {
        var game = TestData.game("General Knowledge", score: 1)
        game.answers = [AnsweredQuestion(question: "Capital of Bahrain?", yourAnswer: "Manama", correctAnswer: "Manama")]
        let history = HistoryViewModel()
        history.searchText = "capital"
        #expect(history.filtered([game] + games).count == 1)
    }

    @Test func groupedByMonthNewestFirst() {
        let sections = HistoryViewModel().sections(games)
        #expect(sections.count >= 2)
        #expect(sections.first!.month > sections.last!.month)
        #expect(sections.reduce(0) { $0 + $1.results.count } == 4)
        // Inside a month, newest game first.
        for section in sections {
            #expect(section.results.map(\.playedAt) == section.results.map(\.playedAt).sorted(by: >))
        }
    }
}

struct MoreStatsTests {
    let calendar = Calendar(identifier: .gregorian)

    @Test func bestStreakIsTheLongestRun() {
        let dates = ["2026-12-01 10:00", "2026-12-02 10:00", "2026-12-03 10:00",   // 3 in a row
                     "2026-12-07 10:00", "2026-12-08 10:00"].map(TestData.day)      // 2 in a row
        #expect(Streak.best(playedOn: dates, calendar: calendar) == 3)
        #expect(Streak.best(playedOn: [], calendar: calendar) == 0)
    }

    @Test func questionsAccuracyAndMostPlayed() {
        let profile = ProfileViewModel()
        profile.show([
            TestData.game("Science", score: 8, total: 10),
            TestData.game("Science", score: 4, total: 10),
            TestData.game("Memory", score: 3, total: 5),
        ])
        #expect(profile.questionsAnswered == 25)
        #expect(profile.accuracyText == 0.6.formatted(.percent.precision(.fractionLength(0))))
        #expect(profile.mostPlayedCategory == "Science")
    }

    @Test func emptyStats() {
        let profile = ProfileViewModel()
        profile.show([])
        #expect(profile.accuracyText == "–")
        #expect(profile.mostPlayedCategory == nil)
        #expect(profile.currentStreak == 0)
        #expect(ProfileViewModel.daysText(1) == "1 day")
        #expect(ProfileViewModel.daysText(3) == "3 days")
    }

    @Test func shareCardRendersAnImage() throws {
        let card = ProgressCardData(name: "Yusuf", initial: "Y", games: "10", winRate: "50%",
                                    average: "7.0", streak: "3 days", mostPlayed: "Science")
        let data = ShareableProgress(card: card).pngData()
        let image = try #require(UIImage(data: data))
        #expect(image.size.width > 300)
    }

    @Test func progressFollowsNewResults() {
        let progress = ProgressViewModel(results: [])
        #expect(progress.averageAccuracy == nil)
        progress.results = [TestData.game(score: 8)]          // a game arrives live
        #expect(progress.averageAccuracy == 0.8)
    }
}

struct EditProfileLeaveTests {
    @Test func noChangesLeavesStraightAway() {
        let form = EditProfileViewModel(user: TestData.user(favourites: ["Science"]), uploader: FakeUploader())
        #expect(form.hasChanges == false)
        #expect(form.requestLeave() == true)
        #expect(form.isDiscardDialogShown == false)
    }

    @Test func changesAskFirst() {
        let form = EditProfileViewModel(user: TestData.user(favourites: ["Science"]), uploader: FakeUploader())
        form.toggle("Bahrain")
        #expect(form.hasChanges)
        #expect(form.requestLeave() == false)
        #expect(form.isDiscardDialogShown)
    }

    @Test func typingTheSameNameBackIsNotAChange() {
        let form = EditProfileViewModel(user: TestData.user(name: "Yusuf"), uploader: FakeUploader())
        form.username = "Yusu"
        #expect(form.hasChanges)
        form.username = "Yusuf "
        #expect(form.hasChanges == false)
    }
}

struct NotificationActionsTests {
    @Test func markAllReadOnScreen() async {
        let viewModel = NotificationsViewModel()
        viewModel.show([
            AppNotification(kind: .badge, title: "A", message: ""),
            AppNotification(kind: .weekly, title: "B", message: ""),
        ])
        #expect(viewModel.unreadCount == 2)
        await viewModel.markAllRead(for: "test-uid-not-in-firestore")
        #expect(viewModel.unreadCount == 0)
    }

    @Test func demoEmailsAreRecognised() {
        #expect(SessionStore.isDemoEmail("player@polyquiz.test"))
        #expect(SessionStore.isDemoEmail("Host@PolyQuiz.TEST"))
        #expect(!SessionStore.isDemoEmail("yusuf@polytechnic.bh"))
    }
}
