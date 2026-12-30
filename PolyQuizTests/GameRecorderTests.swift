//
//  GameRecorderTests.swift
//  PolyQuizTests — Yusuf (202305253)
//  Saving a finished game to the player's history.
//

import Foundation
import Testing
@testable import PolyQuiz

@Suite("Saving a finished game")
struct GameRecorderTests {
    private let answers = [
        AnsweredQuestion(question: "Capital of Bahrain?", selected: "Manama", correct: "Manama"),
        AnsweredQuestion(question: "The Red Planet?", selected: "Venus", correct: "Mars"),
        AnsweredQuestion(question: "Sides of a hexagon?", selected: nil, correct: "6"),
    ]

    private func game(_ answers: [AnsweredQuestion]) -> GameResult {
        GameResult(category: "Science", difficulty: "Easy", answers: answers)
    }

    @Test("The score is counted from the answers")
    func score() {
        let result = game(answers)
        #expect(result.score == 1)
        #expect(result.total == 3)
        #expect(result.place == nil)
    }

    @Test("A question that ran out of time is a mistake with no answer")
    func timeRanOut() {
        #expect(!answers[2].isCorrect)
        #expect(answers[2].yourAnswer == "No answer")
        #expect(MistakesViewModel.mistakes(from: [game(answers)]).count == 2)
    }

    @Test("Finishing place in a room", arguments: [
        (450, [450, 300, 120], 1), (300, [450, 300, 120], 2), (120, [450, 300, 120], 3),
        (300, [300, 300, 120], 1), (120, [300, 300, 120], 3),
    ])
    func place(mine: Int, all: [Int], expected: Int) {
        #expect(GameResult.place(myScore: mine, allScores: all) == expected)
    }

    @Test("Playing alone in a room is not a win")
    func placeAlone() {
        #expect(GameResult.place(myScore: 450, allScores: [450]) == nil)
    }

    @Test("Room points are kept, and games saved without them still open")
    func points() throws {
        var result = GameResult(category: "Science", difficulty: "Easy", answers: answers, place: 1, points: 137)
        let decoded = try JSONDecoder().decode(GameResult.self, from: JSONEncoder().encode(result))
        #expect(decoded.points == 137)

        result.points = nil     // saved the same way as an older game: no "points" at all
        let data = try JSONEncoder().encode(result)
        #expect(!String(decoding: data, as: UTF8.self).contains("\"points\""))
        #expect(try JSONDecoder().decode(GameResult.self, from: data).points == nil)
    }

    @Test("The game is saved for the logged-in player")
    func saves() async {
        var saved: [(GameResult, String)] = []
        let recorder = GameRecorder { saved.append(($0, $1)) }
        let result = game(answers)
        #expect(await recorder.record(result, for: "uid-1") == .saved)
        #expect(saved.count == 1)
        #expect(saved.first?.0 == result)
        #expect(saved.first?.1 == "uid-1")
    }

    @Test("Nothing is saved when logged out or when there are no answers")
    func nothingToSave() async {
        var calls = 0
        let recorder = GameRecorder { _, _ in calls += 1 }
        #expect(await recorder.record(game(answers), for: nil) == .notSaved)
        #expect(await recorder.record(game([]), for: "uid-1") == .notSaved)
        #expect(calls == 0)
    }

    @Test("Without a connection the game waits; other errors are reported")
    func errors() async {
        let offline = GameRecorder { _, _ in throw DatabaseTimeoutError() }
        let refused = GameRecorder { _, _ in throw CocoaError(.userCancelled) }
        #expect(await offline.record(game(answers), for: "uid-1") == .waitingForConnection)
        #expect(await refused.record(game(answers), for: "uid-1") == .notSaved)
    }
}
