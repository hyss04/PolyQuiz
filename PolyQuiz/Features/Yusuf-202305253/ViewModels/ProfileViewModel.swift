//
//  ProfileViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//

import Foundation
import Observation

/// A milestone shown in the Badges row of the Profile.
/// (The full badge collection is Hasan's Feature 6; these four come from the player's games.)
struct ProfileBadge: Identifiable {
    let title: String
    let icon: String
    let isEarned: Bool

    var id: String { title }
}

/// State of the Profile tab: the player's games and the stats worked out from them (MVVM).
@Observable
final class ProfileViewModel {
    private(set) var results: [GameResult] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    var banner: Banner?

    private let service = ProfileService()

    // MARK: Stats

    var gamesPlayed: Int { results.count }

    /// "68%", or "–" when no ranked game was played (practice games have no place).
    var winRateText: String {
        let ranked = results.filter { $0.place != nil }
        guard !ranked.isEmpty else { return "–" }
        let rate = Double(ranked.filter(\.isWin).count) / Double(ranked.count)
        return rate.formatted(.percent.precision(.fractionLength(0)))
    }

    /// Average score out of 10, e.g. "7.4", or "–" before the first game.
    var averageScoreText: String {
        guard !results.isEmpty else { return "–" }
        let average = results.map { $0.accuracy * 10 }.reduce(0, +) / Double(results.count)
        return average.formatted(.number.precision(.fractionLength(1)))
    }

    /// The newest games for the Quiz history list.
    var recentResults: [GameResult] { Array(results.prefix(5)) }

    var badges: [ProfileBadge] {
        [
            ProfileBadge(title: "First game", icon: "star", isEarned: !results.isEmpty),
            ProfileBadge(title: "First win", icon: "trophy", isEarned: results.contains(where: \.isWin)),
            ProfileBadge(title: "Perfect score", icon: "checkmark.seal",
                         isEarned: results.contains { $0.score == $0.total && $0.total > 0 }),
            ProfileBadge(title: "10 games", icon: "flame", isEarned: results.count >= 10),
        ]
    }

    // MARK: Loading

    /// Loads the user's games from Firestore.
    func load(for user: User) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false; hasLoaded = true }

        do {
            var loaded = try await service.loadResults(for: user.id)
            #if DEBUG
            // Demo accounts get sample games the first time, so every screen can be shown.
            if loaded.isEmpty, user.email.hasSuffix("@polyquiz.test") {
                try await service.addSampleData(for: user.id)
                loaded = try await service.loadResults(for: user.id)
            }
            #endif
            results = loaded
        } catch {
            banner = Banner(kind: .error, title: "Couldn't load your games",
                            message: "Check your connection and pull down to try again.")
        }
    }

    /// For previews only.
    func show(_ results: [GameResult]) {
        self.results = results
        hasLoaded = true
    }
}

extension Banner {
    static let profileSaved = Banner(kind: .success,
                                     title: "Profile updated",
                                     message: "Your changes have been saved.")
    static let passwordChanged = Banner(kind: .success,
                                        title: "Password updated",
                                        message: "Use your new password next time you log in.")
}
