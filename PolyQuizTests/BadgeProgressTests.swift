//
//  BadgeProgressTests.swift
//  PolyQuizTests — Yusuf (202305253)
//  Badge progress counted from the player's saved games.
//

import Foundation
import Testing
@testable import PolyQuiz

@MainActor
@Suite("Badges from saved games")
struct BadgeProgressTests {
    /// A new player for each test: the tests run at the same time and progress is saved per player.
    private let playerID = "badge-test-\(UUID().uuidString)"

    private func game(score: Int = 5, place: Int? = nil, hour: Int = 15) -> GameResult {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: hour))!
        return GameResult(category: "Science", difficulty: "Easy", score: score, total: 10,
                          place: place, playedAt: date)
    }

    private func newPlayer() -> AppSessionStore {
        let store = AppSessionStore()
        store.restore(for: playerID)
        return store
    }

    private func badge(_ id: String, in store: AppSessionStore) -> Badge? {
        store.badges.first { $0.id == id }
    }

    @Test("Games, wins, perfect scores and night games are counted")
    func counts() {
        let stats = BadgeStats(results: [
            game(place: 1), game(place: 2), game(score: 10), game(score: 10, place: 1, hour: 2),
            game(hour: 4), game(hour: 5),
        ])
        #expect(stats == BadgeStats(gamesPlayed: 6, perfectSessions: 2, nightGames: 2, wins: 2))
    }

    @Test("Winning a room unlocks First Win and moves 10 Wins")
    func roomWin() {
        let store = newPlayer()
        #expect(badge("firstwin", in: store)?.isUnlocked == false)
        store.updateBadges(from: [game(place: 1), game(place: 3)])
        #expect(badge("firstwin", in: store)?.isUnlocked == true)
        #expect(badge("10wins", in: store)?.progress == 1)
        #expect(badge("100games", in: store)?.progress == 2)
        #expect(store.newBadge?.id == "firstwin")
        #expect(store.currentUser?.xp == 20)
    }

    @Test("A badge pays its XP once, even when the games load again")
    func unlocksOnce() {
        let store = newPlayer()
        store.updateBadges(from: [game(place: 1)])
        store.updateBadges(from: [game(place: 1)])
        #expect(store.currentUser?.xp == 20)

        // The next launch of the app.
        let relaunched = AppSessionStore()
        relaunched.restore(for: playerID)
        relaunched.updateBadges(from: [game(place: 1)])
        #expect(relaunched.currentUser?.xp == 20)
        #expect(relaunched.newBadge == nil)
    }

    @Test("A practice game counts once: on the phone and in Firestore it is the same game")
    func noDoubleCount() {
        let store = newPlayer()
        store.recordPractice(PracticeResult(category: .science, difficulty: .easy, timed: false,
                                            answers: [], xpEarned: 0, nextDifficulty: .easy))
        #expect(badge("100games", in: store)?.progress == 1)
        store.updateBadges(from: [game()])
        #expect(badge("100games", in: store)?.progress == 1)
        store.updateBadges(from: [game(), game()])
        #expect(badge("100games", in: store)?.progress == 2)
    }

    @Test("Win badges lead to Rooms, because Practice has no winner")
    func winButton() {
        for id in ["firstwin", "10wins"] {
            let badge = Badge.samples.first { $0.id == id }!
            #expect(BadgeRules.action(for: badge)?.tab == .rooms)
        }
    }
}
