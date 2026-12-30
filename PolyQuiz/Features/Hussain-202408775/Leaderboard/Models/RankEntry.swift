import Foundation

/// One player's place in the ranking.
struct PolyRankEntry: Identifiable, Equatable {
    /// The player's user id.
    let id: String
    let rank: Int
    let name: String
    let points: Int
    let isCurrentUser: Bool
    let isFriend: Bool
    let gamesPlayed: Int
    let winRateText: String
}

/// One player as read from Firestore, before ranking.
struct LeaderboardPlayer: Equatable {
    let id: String
    let name: String
    let score: LeaderboardScore?
    let stats: PublicStats?

    func points(period: LeaderboardPeriod, category: String?) -> Int {
        if let score { return score.points(period: period, category: category) }
        // Players who haven't opened this version yet only have their all-time summary.
        guard period == .allTime, category == nil else { return 0 }
        return (stats?.correct ?? 0) * LeaderboardScore.pointsPerCorrectAnswer
    }

    /// Highest points first; the same points share a rank. Players without points are left out.
    static func ranked(_ players: [LeaderboardPlayer], period: LeaderboardPeriod, category: String?,
                       currentUserID: String, friendIDs: Set<String>) -> [PolyRankEntry] {
        var scored: [(player: LeaderboardPlayer, points: Int)] = []
        for player in players where player.stats?.isHidden != true {
            let points = player.points(period: period, category: category)
            if points > 0 { scored.append((player, points)) }
        }
        scored.sort { first, second in
            if first.points != second.points { return first.points > second.points }
            return first.player.name < second.player.name
        }

        var entries: [PolyRankEntry] = []
        for (index, item) in scored.enumerated() {
            let sharesRank = entries.last?.points == item.points
            entries.append(PolyRankEntry(
                id: item.player.id,
                rank: sharesRank ? entries[index - 1].rank : index + 1,
                name: item.player.name,
                points: item.points,
                isCurrentUser: item.player.id == currentUserID,
                isFriend: friendIDs.contains(item.player.id),
                gamesPlayed: item.player.stats?.games ?? 0,
                winRateText: item.player.stats?.winRateText ?? "–"))
        }
        return entries
    }
}
