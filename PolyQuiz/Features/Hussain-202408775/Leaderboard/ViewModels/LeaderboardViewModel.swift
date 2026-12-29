import Foundation
import Combine

@MainActor
final class PolyLeaderboardViewModel: ObservableObject {
    @Published var scope: LeaderboardScope = .global
    @Published var period: LeaderboardPeriod = .weekly
    @Published var selectedCategory: QuizCategoryOption = .reasoning
    @Published var searchText: String = ""
    @Published var showChampion: Bool = false
    @Published var selectedPlayer: PolyRankEntry?
    @Published var errorMessage: String?
    @Published private var data: LeaderboardData?
    @Published private var loadError: String?

    private(set) var userID = ""
    private let service: PolyLeaderboardServicing

    init(service: PolyLeaderboardServicing? = nil) {
        self.service = service ?? FirestoreLeaderboardService()
    }

    /// The ranking for the chosen filters.
    var entries: [PolyRankEntry] {
        guard let data else { return [] }
        var players = data.players
        if scope == .friends {
            players = players.filter { data.friendIDs.contains($0.id) || $0.id == userID }
        }
        return LeaderboardPlayer.ranked(players, period: period,
                                        category: scope == .category ? selectedCategory.rawValue : nil,
                                        currentUserID: userID, friendIDs: data.friendIDs)
    }

    var state: LeaderboardLoadState {
        guard let data else { return loadError.map { .error($0) } ?? .loading }
        if scope == .friends, data.friendIDs.isEmpty {
            return .empty("Tap a player in Global and add them as a friend to see how you rank.")
        }
        return entries.isEmpty ? .empty("Play a game to be the first on this board.") : .loaded
    }

    var filteredEntries: [PolyRankEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return entries }
        return entries.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    /// The top three, hidden while searching.
    var podiumEntries: [PolyRankEntry] {
        searchText.isEmpty ? Array(entries.prefix(3)) : []
    }

    var currentUserEntry: PolyRankEntry? {
        entries.first(where: \.isCurrentUser)
    }

    func isFriend(_ playerID: String) -> Bool {
        data?.friendIDs.contains(playerID) ?? false
    }

    func load(userID: String) async {
        self.userID = userID
        loadError = nil
        do {
            data = try await service.load(for: userID)
        } catch is CancellationError {
            return
        } catch {
            print("Leaderboard load failed: \(error)")
            // A ranking that is already on screen stays there.
            loadError = "Check your connection and try again."
        }
    }

    func toggleFriend(_ playerID: String) async {
        let adding = !isFriend(playerID)
        do {
            try await service.setFriend(playerID, isFriend: adding, for: userID)
            if adding { data?.friendIDs.insert(playerID) } else { data?.friendIDs.remove(playerID) }
        } catch {
            errorMessage = "Your friends list wasn't changed. Check your connection and try again."
        }
    }
}
