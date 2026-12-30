//
//  PublicProfileViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  The read-only profile other players see (from the leaderboard, rooms, …).
//
//  Privacy: a player's games (users/{uid}/results) can only be read by that player
//  (Firestore rules). So each player's app keeps a small summary, `publicStats`, on their
//  own users/{uid} document, and other players read only that. No email or settings are shown.
//

import Foundation
import Observation

/// The summary of a player's games that other players may see.
struct PublicStats: Codable, Equatable {
    var games: Int = 0
    var rankedGames: Int = 0          // games with a place (rooms, tournaments)
    var wins: Int = 0
    var questions: Int = 0
    var correct: Int = 0
    var perfectGames: Int = 0
    var averageScore: Double = 0      // out of 10
    var bestStreak: Int = 0
    var mostPlayed: String?
    /// The player turned off "Show my stats to other players" (nil in older documents = shown).
    var hidden: Bool?

    var isHidden: Bool { hidden == true }

    init() {}

    /// What a private player shares: only what their badges already show (no numbers).
    func privateVersion() -> PublicStats {
        var stats = PublicStats()
        stats.hidden = true
        stats.games = games >= 10 ? 10 : min(games, 1)
        stats.wins = min(wins, 1)
        stats.perfectGames = min(perfectGames, 1)
        return stats
    }

    init(results: [GameResult], calendar: Calendar = .current) {
        games = results.count
        rankedGames = results.filter { $0.place != nil }.count
        wins = results.filter(\.isWin).count
        questions = results.map(\.total).reduce(0, +)
        correct = results.map(\.score).reduce(0, +)
        perfectGames = results.filter { $0.total > 0 && $0.score == $0.total }.count
        averageScore = results.isEmpty ? 0 : results.map { $0.accuracy * 10 }.reduce(0, +) / Double(results.count)
        bestStreak = Streak.best(playedOn: results.map(\.playedAt), calendar: calendar)
        let counts = Dictionary(grouping: results, by: \.category).mapValues(\.count)
        mostPlayed = counts.max { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }?.key
    }

    var winRateText: String {
        guard rankedGames > 0 else { return "–" }
        return (Double(wins) / Double(rankedGames)).formatted(.percent.precision(.fractionLength(0)))
    }

    var averageScoreText: String {
        games > 0 ? averageScore.formatted(.number.precision(.fractionLength(1))) : "–"
    }

    var accuracyText: String {
        guard questions > 0 else { return "–" }
        return (Double(correct) / Double(questions)).formatted(.percent.precision(.fractionLength(0)))
    }

    var badges: [ProfileBadge] {
        ProfileBadge.milestones(games: games, wins: wins, perfectGames: perfectGames)
    }
}

/// What the public profile shows about a player (never the email).
struct PublicPlayer: Equatable {
    let id: String
    let name: String
    let photoURL: String?
    let role: UserRole
    let favouriteCategories: [String]
    let memberSince: Date
    let stats: PublicStats?

    var initial: String { name.first.map { String($0).uppercased() } ?? "?" }

    init(user: User, stats: PublicStats?) {
        id = user.id
        name = user.name
        photoURL = user.PFP
        role = user.userRole
        favouriteCategories = user.currentFavourites
        memberSince = user.createdAt
        self.stats = stats
    }
}

/// Keeps the player's own `publicStats` up to date. Writes only when the numbers change.
/// If the player made their stats private, only the badge-level summary is written.
enum PublicStatsSync {
    private static var lastSaved: [String: PublicStats] = [:]
    private static var hiddenByUser: [String: Bool] = [:]
    private static var lastResults: [String: [GameResult]] = [:]

    /// Read once from the player's own document, then remembered.
    static func isHidden(_ uid: String) async -> Bool {
        if let hidden = hiddenByUser[uid] { return hidden }
        let hidden = (try? await ProfileService().loadPublicPlayer(uid))?.stats?.isHidden ?? false
        hiddenByUser[uid] = hidden
        return hidden
    }

    static func publish(_ results: [GameResult], for uid: String) async {
        lastResults[uid] = results
        try? await save(results, for: uid)
    }

    /// Settings → "Show my stats to other players".
    static func setHidden(_ hidden: Bool, for uid: String) async throws {
        let previous = hiddenByUser[uid]
        hiddenByUser[uid] = hidden
        do {
            let results: [GameResult]
            if let known = lastResults[uid] {
                results = known
            } else {
                results = try await ProfileService().loadResults(for: uid)
            }
            try await save(results, for: uid)
        } catch {
            hiddenByUser[uid] = previous
            throw error
        }
    }

    private static func save(_ results: [GameResult], for uid: String) async throws {
        let full = PublicStats(results: results)
        let hidden = await isHidden(uid)
        try? await FirestoreLeaderboardService.publish(results, hidden: hidden, for: uid)
        let stats = hidden ? full.privateVersion() : full
        guard lastSaved[uid] != stats else { return }
        try await ProfileService().savePublicStats(stats, for: uid)
        lastSaved[uid] = stats
    }
}

/// State of the public profile screen (MVVM).
@Observable
final class PublicProfileViewModel {
    /// What the screen shows.
    enum State: Equatable {
        case loading
        case loaded(PublicPlayer)
        case notFound
        case failed
    }

    private(set) var state: State = .loading
    private let service = ProfileService()

    /// Loads another player's public profile.
    func load(userID: String) async {
        if case .loaded = state {} else { state = .loading }
        do {
            if let player = try await service.loadPublicPlayer(userID) {
                state = .loaded(player)
            } else {
                state = .notFound
            }
        } catch {
            state = .failed
        }
    }

    static func memberSinceText(_ date: Date) -> String {
        "Playing since \(date.formatted(.dateTime.month(.wide).year()))"
    }
}
