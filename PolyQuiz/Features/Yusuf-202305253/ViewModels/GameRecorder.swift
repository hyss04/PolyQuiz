//
//  GameRecorder.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  Saves a finished game to the player's history. Practice, Rooms and Tournaments call this
//  once when a game ends:
//
//      @Environment(SessionStore.self) private var session
//
//      session.saveGame(category: "Science", difficulty: "Easy", answers: [
//          AnsweredQuestion(question: "…", selected: "Mars", correct: "Mars")
//      ])
//
//  Rooms also pass the finishing place, so wins are counted:
//
//      place: GameResult.place(myScore: 450, allScores: [450, 300, 120])
//
//  and the points earned, so the leaderboard counts the speed bonus too:
//
//      points: 450
//
//  and quizID when a created quiz was played, so its creator sees the plays:
//
//      quizID: quiz.id
//

import Foundation

extension AnsweredQuestion {
    static let noAnswer = "No answer"

    /// `selected` is nil when the time ran out before the player chose an answer.
    init(question: String, selected: String?, correct: String) {
        self.init(question: question, yourAnswer: selected ?? Self.noAnswer, correctAnswer: correct)
    }
}

extension GameResult {
    /// A finished game made from its answers, so the score always matches them.
    /// `gameID`: the same id saves the same game again instead of adding a second one.
    init(gameID: String = UUID().uuidString, category: String, difficulty: String,
         answers: [AnsweredQuestion], place: Int? = nil, points: Int? = nil,
         quizID: String? = nil, playedAt: Date = .now) {
        self.init(id: gameID, category: category, difficulty: difficulty,
                  score: answers.filter(\.isCorrect).count, total: answers.count,
                  place: place, playedAt: playedAt, answers: answers, points: points, quizID: quizID)
    }

    /// Finishing place from everyone's points (mine included): 1 = won, and equal points share a place.
    /// nil when nobody else played, so a room with one player is not counted as a win.
    static func place(myScore: Int, allScores: [Int]) -> Int? {
        guard allScores.count > 1 else { return nil }
        return 1 + allScores.filter { $0 > myScore }.count
    }
}

/// Saves one game and says how it went. The save function can be replaced in tests.
struct GameRecorder {
    /// What happened with the finished game.
    enum Outcome: Equatable {
        case saved
        /// No connection: Firestore keeps the game on the phone and sends it later.
        case waitingForConnection
        /// Nobody is logged in, the game has no answers, or Firestore refused it.
        case notSaved
    }

    var save: (GameResult, String) async throws -> Void = { result, uid in
        try await ProfileService().save(result, for: uid)
    }

    /// Saves the game, then updates stats, reminders and widget.
    func record(_ result: GameResult, for uid: String?) async -> Outcome {
        guard let uid, result.total > 0 else { return .notSaved }
        do {
            try await save(result, uid)
            return .saved
        } catch is DatabaseTimeoutError {
            return .waitingForConnection
        } catch {
            return .notSaved
        }
    }
}

extension SessionStore {
    /// Adds a finished game to the logged-in player's history. The Profile, streak, charts and
    /// mistakes update by themselves. Saving continues if the player leaves the screen.
    /// The returned task gives the outcome (`await task.value`), for a screen that wants to show it.
    @discardableResult
    func saveGame(gameID: String = UUID().uuidString, category: String, difficulty: String,
                  answers: [AnsweredQuestion], place: Int? = nil,
                  points: Int? = nil, quizID: String? = nil) -> Task<GameRecorder.Outcome, Never> {
        let result = GameResult(gameID: gameID, category: category, difficulty: difficulty,
                                answers: answers, place: place, points: points, quizID: quizID)
        let player = user       // the player who finished the game, even if someone else logs in next
        return Task {
            let outcome = await GameRecorder().record(result, for: player?.id)
            if outcome != .notSaved, let player,
               let results = try? await ProfileService().loadResults(for: player.id),
               user?.id == player.id {
                await PlayerSummaries.update(for: player, results: results)
            }
            return outcome
        }
    }
}

/// Everything outside the Profile that depends on the player's games.
/// Runs after a game is saved, and from Home when the games change.
enum PlayerSummaries {
    static func update(for user: User, results: [GameResult]) async {
        // Plan the daily reminders again: no reminder today if the player has played.
        await ReminderService.shared.reschedule(results: results, favourites: user.favouriteCategories)
        // The summary other players see on the public profile.
        await PublicStatsSync.publish(results, for: user.id)
        // Plays and average score of the created quizzes, for their creators.
        await QuizPlaySync.publish(results, for: user.id)
        WidgetBridge.update(for: user, results: results)
    }
}
