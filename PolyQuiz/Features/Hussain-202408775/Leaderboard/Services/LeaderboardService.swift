import Foundation

protocol PolyLeaderboardServicing {
    func fetchEntries(
        scope: LeaderboardScope,
        period: LeaderboardPeriod,
        category: QuizCategoryOption,
        simulateError: Bool
    ) async throws -> [PolyRankEntry]
}

final class MockPolyLeaderboardService: PolyLeaderboardServicing {
    func fetchEntries(
        scope: LeaderboardScope,
        period: LeaderboardPeriod,
        category: QuizCategoryOption,
        simulateError: Bool
    ) async throws -> [PolyRankEntry] {
        try await Task.sleep(nanoseconds: 250_000_000)
        if simulateError {
            throw NSError(domain: "PolyQuiz.Leaderboard", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "We couldn't load the rankings right now."
            ])
        }

        let multiplier: Double = {
            switch period {
            case .weekly: return 1.0
            case .monthly: return 3.2
            case .allTime: return 9.5
            }
        }()

        let base: [PolyRankEntry] = [
            PolyRankEntry(rank: 1, name: "Noor", points: Int(9200 * multiplier), isFriend: true, isOnline: true, winRate: 82, gamesPlayed: 120, category: .reasoning),
            PolyRankEntry(rank: 2, name: "Khalid", points: Int(8400 * multiplier), isFriend: true, isOnline: true, winRate: 77, gamesPlayed: 94, category: .bahrain),
            PolyRankEntry(rank: 3, name: "Maryam", points: Int(7100 * multiplier), isFriend: true, isOnline: false, winRate: 74, gamesPlayed: 81, category: .science),
            PolyRankEntry(rank: 4, name: "Faisal", points: Int(6600 * multiplier), isFriend: true, isOnline: false, winRate: 71, gamesPlayed: 60, category: .memory),
            PolyRankEntry(rank: 5, name: "Layla", points: Int(6100 * multiplier), isFriend: false, isOnline: true, winRate: 69, gamesPlayed: 55, category: .language),
            PolyRankEntry(rank: 6, name: "Ahmed", points: Int(5800 * multiplier), isFriend: false, isOnline: false, winRate: 65, gamesPlayed: 48, category: .general),
            PolyRankEntry(rank: 7, name: "Sara", points: Int(5200 * multiplier), isFriend: true, isOnline: true, winRate: 67, gamesPlayed: 44, category: .reasoning),
            PolyRankEntry(rank: 27, name: "You", points: Int(3200 * multiplier), isCurrentUser: true, isFriend: false, isOnline: true, winRate: 68, gamesPlayed: 42, category: .bahrain)
        ]

        switch scope {
        case .global:
            return base
        case .friends:
            return base.filter { $0.isFriend || $0.isCurrentUser }
        case .category:
            let filtered = base.filter { $0.category == category || $0.isCurrentUser }
            return filtered.count <= 1 ? base : filtered
        }
    }
}
