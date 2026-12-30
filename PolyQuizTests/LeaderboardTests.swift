import Foundation
import Testing
@testable import PolyQuiz

@MainActor
struct LeaderboardTests {
    private final class FakeService: PolyLeaderboardServicing {
        var data = LeaderboardData(players: [], friendIDs: [])
        var fails = false
        func load(for userID: String) async throws -> LeaderboardData {
            if fails { throw URLError(.notConnectedToInternet) }
            return data
        }
        func setFriend(_ friendID: String, isFriend: Bool, for userID: String) async throws {
            if fails { throw URLError(.notConnectedToInternet) }
        }
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        LeaderboardPeriod.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func game(_ category: String, _ score: Int, on date: Date = .now) -> GameResult {
        GameResult(category: category, difficulty: "Easy", score: score, total: 10, playedAt: date)
    }

    private func player(_ id: String, _ results: [GameResult], hidden: Bool = false) -> LeaderboardPlayer {
        let stats = PublicStats(results: results)
        return LeaderboardPlayer(id: id, name: id, score: LeaderboardScore(results: results),
                                 stats: hidden ? stats.privateVersion() : stats)
    }

    @Test func pointsFollowTheWeekAndTheMonth() {
        let now = date(2026, 12, 30)      // Wednesday
        let score = LeaderboardScore(results: [
            game("Bahrain", 5, on: date(2026, 12, 28)),
            game("Science", 4, on: date(2026, 12, 27)),   // Sunday, the week before
            game("Bahrain", 3, on: date(2026, 11, 30))
        ], now: now)
        #expect(score.points(period: .weekly, category: nil, now: now) == 500)
        #expect(score.points(period: .monthly, category: nil, now: now) == 900)
        #expect(score.points(period: .allTime, category: nil, now: now) == 1200)
        #expect(score.points(period: .allTime, category: "Bahrain", now: now) == 800)
        // Nobody opened the app since: the old week and month no longer count.
        #expect(score.points(period: .weekly, category: nil, now: date(2027, 1, 5)) == 0)
        #expect(score.points(period: .monthly, category: nil, now: date(2027, 1, 5)) == 0)
    }

    @Test func speedBonusBreaksATie() {
        // Both players answered 5 questions correctly in the same room; one was faster.
        var fast = game("Bahrain", 5), slow = game("Bahrain", 5)
        fast.points = 700
        slow.points = 610
        let ranked = LeaderboardPlayer.ranked([player("slow", [slow]), player("fast", [fast])], period: .weekly,
                                              category: nil, currentUserID: "slow", friendIDs: [])
        #expect(ranked.map(\.id) == ["fast", "slow"])
        #expect(ranked.map(\.points) == [700, 610])
        #expect(ranked.map(\.rank) == [1, 2])
    }

    @Test func gamesWithoutPointsCountCorrectAnswers() {
        var room = game("Bahrain", 5)
        room.points = 640
        #expect(LeaderboardScore(results: [room, game("Bahrain", 3)]).points(period: .allTime, category: "Bahrain") == 940)
        // A room game with every answer wrong earned 0.
        var lost = game("Science", 0)
        lost.points = 0
        #expect(LeaderboardScore(results: [lost]).points(period: .allTime, category: nil) == 0)
    }

    @Test func rankingSharesTiesAndHidesPrivatePlayers() {
        let players = [player("a", [game("Bahrain", 5)]), player("b", [game("Science", 9)]),
                       player("c", [game("Science", 5)]), player("d", []),
                       player("e", [game("Science", 10)], hidden: true), player("f", [game("Memory", 1)])]
        let ranked = LeaderboardPlayer.ranked(players, period: .weekly, category: nil,
                                              currentUserID: "c", friendIDs: ["a"])
        #expect(ranked.map(\.id) == ["b", "a", "c", "f"])
        #expect(ranked.map(\.rank) == [1, 2, 2, 4])
        #expect(ranked.first(where: \.isCurrentUser)?.id == "c")
        #expect(ranked.filter(\.isFriend).map(\.id) == ["a"])
    }

    @Test func topThreeAreOnlyOnThePodium() async {
        let service = FakeService()
        service.data.players = (1...5).map { player("p\($0)", [game("Bahrain", 10 - $0)]) }
        let model = PolyLeaderboardViewModel(service: service)
        await model.load(userID: "p5")
        #expect(model.podiumEntries.map(\.id) == ["p1", "p2", "p3"])
        #expect(model.listEntries.map(\.id) == ["p4", "p5"])
        model.searchText = "p1"
        #expect(model.podiumEntries.isEmpty)
        #expect(model.listEntries.map(\.id) == ["p1"])
    }

    @Test func refreshesAtMidnightInBahrain() {
        #expect(LeaderboardPeriod.nextMidnight(after: date(2026, 12, 30)) == date(2026, 12, 31).addingTimeInterval(-12 * 3600))
    }

    @Test func filtersAndFriends() async {
        let service = FakeService()
        service.data.players = [player("me", [game("Bahrain", 2)]), player("noor", [game("Science", 6)]),
                                player("ali", [game("Bahrain", 7)])]
        let model = PolyLeaderboardViewModel(service: service)
        #expect(model.state == .loading)
        await model.load(userID: "me")
        #expect(model.podiumEntries.map(\.id) == ["ali", "noor", "me"])

        model.scope = .category
        model.selectedCategory = .bahrain
        #expect(model.entries.map(\.id) == ["ali", "me"])

        model.scope = .friends
        #expect(model.state != .loaded)
        await model.toggleFriend("noor")
        #expect(model.entries.map(\.id) == ["noor", "me"])
        await model.toggleFriend("noor")
        #expect(!model.isFriend("noor"))
    }

    @Test func failureShowsAnErrorAndKeepsAnOldRanking() async {
        let service = FakeService()
        service.fails = true
        let model = PolyLeaderboardViewModel(service: service)
        await model.load(userID: "me")
        #expect(model.state == .error("Check your connection and try again."))

        service.fails = false
        service.data.players = [player("me", [game("Bahrain", 2)])]
        await model.load(userID: "me")
        service.fails = true
        await model.load(userID: "me")
        #expect(model.state == .loaded)
        await model.toggleFriend("x")
        #expect(model.errorMessage != nil)
        #expect(!model.isFriend("x"))
    }
}
