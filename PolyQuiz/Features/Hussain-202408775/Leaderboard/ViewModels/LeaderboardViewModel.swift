import Foundation
import Combine

@MainActor
final class PolyLeaderboardViewModel: ObservableObject {
    @Published var scope: LeaderboardScope = .global
    @Published var period: LeaderboardPeriod = .weekly
    @Published var selectedCategory: QuizCategoryOption = .reasoning
    @Published var searchText: String = ""
    @Published var entries: [PolyRankEntry] = []
    @Published var state: LeaderboardLoadState = .loading
    @Published var showWeeklyChampionModal: Bool = false
    @Published var selectedPlayer: PolyRankEntry?
    @Published var sentRequestNames: Set<String> = []
    @Published var simulateNetworkError: Bool = false

    private let service: PolyLeaderboardServicing
    private var loadTask: Task<Void, Never>?

    init(service: PolyLeaderboardServicing? = nil) {
        self.service = service ?? MockPolyLeaderboardService()
    }

    var filteredEntries: [PolyRankEntry] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return entries }
        return entries.filter { $0.name.lowercased().contains(q) }
    }

    var podiumEntries: [PolyRankEntry] {
        Array(filteredEntries.filter { !$0.isCurrentUser }.prefix(3))
    }

    var currentUserEntry: PolyRankEntry? {
        entries.first(where: { $0.isCurrentUser })
    }

    func load() {
        loadTask?.cancel()
        state = .loading
        let currentScope = scope
        let currentPeriod = period
        let currentCategory = selectedCategory
        let shouldFail = simulateNetworkError

        loadTask = Task {
            do {
                let result = try await service.fetchEntries(
                    scope: currentScope,
                    period: currentPeriod,
                    category: currentCategory,
                    simulateError: shouldFail
                )
                guard !Task.isCancelled else { return }
                entries = result
                if result.isEmpty {
                    state = currentScope == .friends
                        ? .empty("Add friends to see how you rank")
                        : .empty("No rankings available yet")
                } else {
                    state = .loaded
                }
            } catch {
                guard !Task.isCancelled else { return }
                state = .error(error.localizedDescription)
            }
        }
    }

    func sendFriendRequest(to playerName: String) {
        sentRequestNames.insert(playerName)
    }
}
