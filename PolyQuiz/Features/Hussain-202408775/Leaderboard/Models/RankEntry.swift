import Foundation

struct PolyRankEntry: Identifiable, Equatable {
    let id: UUID
    let rank: Int
    let name: String
    let points: Int
    let isCurrentUser: Bool
    let isFriend: Bool
    let isOnline: Bool
    let winRate: Int
    let gamesPlayed: Int
    let category: QuizCategoryOption

    init(
        id: UUID = UUID(),
        rank: Int,
        name: String,
        points: Int,
        isCurrentUser: Bool = false,
        isFriend: Bool = false,
        isOnline: Bool = false,
        winRate: Int = 70,
        gamesPlayed: Int = 20,
        category: QuizCategoryOption = .general
    ) {
        self.id = id
        self.rank = rank
        self.name = name
        self.points = points
        self.isCurrentUser = isCurrentUser
        self.isFriend = isFriend
        self.isOnline = isOnline
        self.winRate = winRate
        self.gamesPlayed = gamesPlayed
        self.category = category
    }
}
