//
//  QuizStats.swift
//  PolyQuiz
//
//  Plays and average score of created quizzes, for the creator's My Quizzes.
//
//  A player's games can only be read by that player (Firestore rules). So each player's app keeps
//  a small summary on their own users/{uid} document, the same way as the public stats:
//    playedQuizzes   [quizID, …]                                 (used to find the players of a quiz)
//    quizPlays       { quizID: { plays, correct, questions } }
//  The creator's app adds the summaries of all players together, live. The numbers are always counted
//  again from the saved games, so a game is never counted twice, and nobody can change another
//  player's numbers.
//

import Foundation
import Observation
import FirebaseFirestore

/// How often one player played a quiz, and how well.
struct QuizPlays: Codable, Equatable {
    var plays = 0
    var correct = 0
    var questions = 0

    static func + (left: QuizPlays, right: QuizPlays) -> QuizPlays {
        QuizPlays(plays: left.plays + right.plays, correct: left.correct + right.correct,
                  questions: left.questions + right.questions)
    }

    /// "72%", or "–" before the first game.
    var averageText: String {
        guard questions > 0 else { return "–" }
        return (Double(correct) / Double(questions)).formatted(.percent.precision(.fractionLength(0)))
    }

    /// "3 plays · 72% avg score"
    var text: String {
        guard plays > 0 else { return "No plays yet" }
        return "\(plays == 1 ? "1 play" : "\(plays) plays") · \(averageText) avg score"
    }
}

/// The player's side: keeps my own summary up to date after every game.
enum QuizPlaySync {
    private static var lastSaved: [String: [String: QuizPlays]] = [:]

    static func summary(of results: [GameResult]) -> [String: QuizPlays] {
        results.reduce(into: [:]) { summary, result in
            guard let quizID = result.quizID else { return }
            summary[quizID] = (summary[quizID] ?? QuizPlays())
                + QuizPlays(plays: 1, correct: result.score, questions: result.total)
        }
    }

    /// Saves my own plays on my user document, only when they changed.
    static func publish(_ results: [GameResult], for uid: String) async {
        let summary = summary(of: results)
        guard !summary.isEmpty, lastSaved[uid] != summary else { return }
        do {
            let encoded = try Firestore.Encoder().encode(summary)
            let document = Firestore.firestore().collection("users").document(uid)
            try await withTimeout(seconds: 10) {
                try await document.setData(["quizPlays": encoded, "playedQuizzes": summary.keys.sorted()], merge: true)
            }
            lastSaved[uid] = summary
        } catch {
            print("Quiz plays could not be saved: \(error.localizedDescription)")     // tried again after the next game
        }
    }
}

/// The creator's side: live plays of my quizzes.
@Observable
final class QuizStatsModel {
    private(set) var byQuiz: [String: QuizPlays] = [:]

    @ObservationIgnored private var listeners: [ListenerRegistration] = []
    @ObservationIgnored private var parts: [Int: [String: QuizPlays]] = [:]
    @ObservationIgnored private var watched: Set<String> = []

    func plays(of quizID: String) -> QuizPlays { byQuiz[quizID] ?? QuizPlays() }

    /// All quizzes together.
    var total: QuizPlays { byQuiz.values.reduce(QuizPlays()) { $0 + $1 } }

    /// Adds up everyone's plays of these quizzes, live.
    func watch(_ quizIDs: [String]) {
        guard GameFirebase.isAvailable, watched != Set(quizIDs) else { return }
        stop()
        watched = Set(quizIDs)
        byQuiz = byQuiz.filter { watched.contains($0.key) }
        // one Firestore query can look for 30 quizzes
        let ids = quizIDs.sorted()
        for (part, start) in stride(from: 0, to: ids.count, by: 30).enumerated() {
            let group = Array(ids[start..<min(start + 30, ids.count)])
            let query = Firestore.firestore().collection("users").whereField("playedQuizzes", arrayContainsAny: group)
            listeners.append(query.addSnapshotListener { [weak self] snapshot, _ in
                guard let self, let snapshot else { return }
                let players = snapshot.documents.map { document in
                    (document.get("quizPlays") as? [String: Any])
                        .flatMap { try? Firestore.Decoder().decode([String: QuizPlays].self, from: $0) } ?? [:]
                }
                self.parts[part] = Self.combine(players, quizIDs: group)
                self.byQuiz = self.parts.values.reduce(into: [:]) { $0.merge($1, uniquingKeysWith: { $0 + $1 }) }
            })
        }
    }

    func stop() {
        listeners.forEach { $0.remove() }
        listeners = []
        parts = [:]
        watched = []
    }

    /// Adds the summaries of all players together, only for these quizzes.
    static func combine(_ players: [[String: QuizPlays]], quizIDs: [String]) -> [String: QuizPlays] {
        let wanted = Set(quizIDs)
        return players.reduce(into: [:]) { sum, player in
            sum.merge(player.filter { wanted.contains($0.key) }, uniquingKeysWith: { $0 + $1 })
        }
    }
}
