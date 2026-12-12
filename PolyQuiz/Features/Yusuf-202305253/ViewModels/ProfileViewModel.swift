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

    /// The four milestones (used by the Profile and the public profile).
    static func milestones(games: Int, wins: Int, perfectGames: Int) -> [ProfileBadge] {
        [
            ProfileBadge(title: "First game", icon: "star", isEarned: games > 0),
            ProfileBadge(title: "First win", icon: "trophy", isEarned: wins > 0),
            ProfileBadge(title: "Perfect score", icon: "checkmark.seal", isEarned: perfectGames > 0),
            ProfileBadge(title: "10 games", icon: "flame", isEarned: games >= 10),
        ]
    }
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

    // MARK: More stats

    var currentStreak: Int { Streak.days(playedOn: results.map(\.playedAt)) }
    var bestStreak: Int { Streak.best(playedOn: results.map(\.playedAt)) }

    /// Every question answered in every game.
    var questionsAnswered: Int { results.map(\.total).reduce(0, +) }

    /// Correct answers ÷ all questions, e.g. "69%", or "–".
    var accuracyText: String {
        guard questionsAnswered > 0 else { return "–" }
        let correct = results.map(\.score).reduce(0, +)
        return (Double(correct) / Double(questionsAnswered)).formatted(.percent.precision(.fractionLength(0)))
    }

    /// The category played most often.
    var mostPlayedCategory: String? {
        let counts = Dictionary(grouping: results, by: \.category).mapValues(\.count)
        return results.map(\.category).max { (counts[$0] ?? 0) < (counts[$1] ?? 0) }
    }

    static func daysText(_ days: Int) -> String {
        days == 1 ? "1 day" : "\(days) days"
    }

    /// The newest games for the Quiz history list.
    var recentResults: [GameResult] { Array(results.prefix(5)) }

    var badges: [ProfileBadge] {
        ProfileBadge.milestones(games: results.count,
                                wins: results.filter(\.isWin).count,
                                perfectGames: results.filter { $0.score == $0.total && $0.total > 0 }.count)
    }

    // MARK: Loading

    /// Loads the user's games from Firestore.
    func load(for user: User) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false; hasLoaded = true }

        do {
            results = try await service.loadResults(for: user)
        } catch {
            banner = Banner(kind: .error, title: "Couldn't load your games",
                            message: "Check your connection and pull down to try again.")
        }
    }

    /// Keeps the games up to date while the Profile is open: adds the demo games if needed,
    /// then follows Firestore live, so a game saved anywhere appears straight away.
    func watch(for user: User) async {
        await load(for: user)
        do {
            for try await updated in service.resultsUpdates(for: user.id) {
                results = updated
                hasLoaded = true
                await PublicStatsSync.publish(updated, for: user.id)
            }
        } catch {
            banner = Banner(kind: .error, title: "Lost connection to your games",
                            message: "Pull down to try again.")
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
