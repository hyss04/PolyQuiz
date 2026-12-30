//
//  CreatedQuizTests.swift
//  PolyQuizTests
//  Quizzes made by Quiz Creators and the AI Generator can be chosen and played.
//

import Foundation
import Testing
@testable import PolyQuiz

@MainActor
@Suite("Created quizzes")
struct CreatedQuizTests {
    private func submitted(_ questions: [CreatorQuestion], category: String = "Bahrain",
                           difficulty: String = "Hard") -> SubmittedQuiz {
        var quiz = SubmittedQuiz.sample(.approved)
        quiz.questions = questions
        quiz.category = category
        quiz.difficulty = difficulty
        return quiz
    }

    private let good = CreatorQuestion(id: "1", text: "Capital of Bahrain?", options: ["Riffa", "Manama"],
                                       correctIndex: 1, explanation: "Since 1783.")

    @Test("An approved quiz keeps its name, category, time and questions")
    func playable() throws {
        let quiz = try #require(PlayableQuiz(submitted([good])))
        #expect(quiz.title == "Bahrain History")
        #expect(quiz.details == "Bahrain · Hard · 1 question")
        #expect(quiz.secondsPerQuestion == 20)
        #expect(quiz.questions.first?.explanation == "Since 1783.")
        #expect(quiz.questions.first?.timeLimitSeconds == 20)
        #expect(quiz.gameQuestions.map(\.text) == ["Capital of Bahrain?"])
        #expect(quiz.roomCategory == .bahrain)
        #expect(quiz.roomDifficulty == .hard)
    }

    @Test("Questions that can't be played are left out")
    func unplayable() {
        let flagged = CreatorQuestion(text: "Flagged", options: ["A", "B"], correctIndex: 0, isFlagged: true)
        let picture = CreatorQuestion(text: "Which flag is this?", options: ["A", "B"], correctIndex: 0, imageData: Data([1]))
        let broken = CreatorQuestion(text: "No answer", options: ["A", "B"], correctIndex: 7)
        let fifth = CreatorQuestion(text: "Fifth option", options: ["A", "B", "C", "D", "E"], correctIndex: 4)
        #expect(PlayableQuiz(submitted([flagged, picture, broken, fifth, good]))?.questions.map(\.id) == ["1"])
        #expect(PlayableQuiz(submitted([flagged, picture, broken, fifth])) == nil)
        #expect(PlayableQuiz(submitted([])) == nil)
    }

    @Test("An unknown category or difficulty doesn't lose the quiz")
    func unknownNames() {
        let quiz = PlayableQuiz(submitted([good], category: "Animals", difficulty: ""))
        #expect(quiz?.category == .generalKnowledge)
        #expect(quiz?.difficulty == .medium)
    }

    @Test("Practice plays the questions of the chosen quiz")
    func practice() async throws {
        let quiz = try #require(PlayableQuiz(submitted([good])))
        let questions = try await CreatedQuizProvider(quiz: quiz)
            .questions(category: .science, difficulty: .easy, count: 10)
        #expect(questions == quiz.questions)
    }

    @Test("Questions saved with a room come back the same; broken ones are skipped")
    func roomQuestions() throws {
        let quiz = try #require(PlayableQuiz(submitted([good])))
        var saved = quiz.gameQuestions.map { GameFirebase.data(for: $0) }
        saved.append(["text": "Broken", "options": ["A"], "correctIndex": 3])
        #expect(GameFirebase.questions(from: saved) == quiz.gameQuestions)
        #expect(GameFirebase.questions(from: nil).isEmpty)
    }

    @Test("A tournament round plays the chosen quiz in its own category")
    func tournamentRound() throws {
        let quiz = try #require(PlayableQuiz(submitted([good])))
        var tournament = Tournament.hostedSamples[0]
        tournament.category = .science
        tournament.playedRounds = 0
        tournament.rounds = [TournamentRound(quiz: TournamentQuiz(quiz))]
        let room = TournamentsViewModel(tournaments: [tournament]).roundRoom(for: tournament)
        #expect(room.questions == quiz.gameQuestions)
        #expect(room.quizTitle == "Bahrain History")
        #expect(room.category == .bahrain)
        #expect(room.secondsPerQuestion == 20)
    }

    @Test("Mixed questions never repeat a question")
    func mixedQuestions() {
        for category in Room.Category.allCases {
            let texts = QuestionBank.questions(category: category, difficulty: .hard, count: 100, seed: "A").map { $0.text.lowercased() }
            #expect(texts.count == 60)
            #expect(Set(texts).count == texts.count)
        }
    }

    @Test("Create Quiz can use the AI Generator's questions")
    func aiQuestions() {
        let made = PolyGeneratedQuestion(prompt: "Capital of Bahrain?", options: ["Riffa", "Manama"],
                                         correctIndex: 1, explanation: "")
        let question = CreatorQuestion(made)
        #expect(question.text == "Capital of Bahrain?")
        #expect(question.options[question.correctIndex] == "Manama")
        #expect(question.explanation == nil)
        #expect(PlayableQuiz(submitted([question]))?.questions.count == 1)
    }

    @Test("The podium has three medals")
    func medals() {
        #expect((1...3).allSatisfy { Medal.color(rank: $0) != nil })
        #expect(Medal.color(rank: 4) == nil)
    }
}
