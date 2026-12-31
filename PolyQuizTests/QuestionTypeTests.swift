//
//  QuestionTypeTests.swift
//  PolyQuizTests
//  Every kind of question a creator can make is played and scored in Practice, Rooms and Tournaments.
//

import Foundation
import Testing
@testable import PolyQuiz

@MainActor
@Suite("Question types")
struct QuestionTypeTests {
    private let choice = CreatorQuestion(id: "choice", text: "Capital of Bahrain?",
                                         options: ["Riffa", "Manama", "Isa Town", "Muharraq"], correctIndex: 1)
    private let trueFalse = CreatorQuestion(id: "tf", text: "Bahrain is an island.", options: ["True", "False"], correctIndex: 0)
    private let typed = CreatorQuestion(id: "typed", text: "Currency of Bahrain?", options: ["Bahraini Dinar"], correctIndex: 0,
                                        explanation: "Used since 1965.")
    private let picture = CreatorQuestion(id: "picture", text: "Which flag is this?", options: ["Bahrain"], correctIndex: 0,
                                          imageData: Data([1, 2, 3]))

    private func quiz() throws -> PlayableQuiz {
        var quiz = SubmittedQuiz.sample(.approved)
        quiz.questions = [choice, trueFalse, typed, picture]
        return try #require(PlayableQuiz(quiz))
    }

    private func practice(timed: Bool = false) throws -> PracticeSession {
        PracticeSession(category: .bahrain, difficulty: .easy, timed: timed, questions: try quiz().questions)
    }

    @Test("The form knows the type of each question")
    func types() {
        #expect([choice, trueFalse, typed].map(\.type) == [.multipleChoice, .trueFalse, .typeAnswer])
    }

    @Test("No type is left out of an approved quiz")
    func allPlayable() throws {
        let quiz = try quiz()
        #expect(quiz.questions.map(\.id) == ["choice", "tf", "typed", "picture"])
        #expect(quiz.questions.map(\.isTyped) == [false, false, true, true])
        #expect(quiz.questions[3].imageData == Data([1, 2, 3]))
    }

    @Test("Small differences in a typed answer are accepted", arguments: [
        "Bahraini Dinar", "bahraini dinar", "  BAHRAINI   dinar ", "Bahraini Dinar.", "the Bahraini Dinar", "Bahrainí Dinar"
    ])
    func accepted(text: String) {
        #expect(TypedAnswer.matches(text, "Bahraini Dinar"))
    }

    @Test("Wrong typed answers are not accepted")
    func refused() {
        for text in ["", "   ", "Dinar", "Bahraini Dollar", "BahrainiDinar"] {
            #expect(!TypedAnswer.matches(text, "Bahraini Dinar"), "\(text)")
        }
        #expect(!TypedAnswer.matches("5", "-5"))
        #expect(!TypedAnswer.matches("35", "3.5"))
        #expect(!TypedAnswer.matches("C", "C++"))
        #expect(TypedAnswer.matches("don\u{2019}t", "don't"))
        #expect(TypedAnswer.matches("\u{0627}\u{0644}\u{0645}\u{0646}\u{0627}\u{0645}\u{0629}", "\u{0627}\u{0644}\u{0645}\u{0646}\u{0627}\u{0645}\u{0629}"))
    }

    @Test("Practice scores every type")
    func practiceGame() throws {
        let game = try practice()
        game.submit(typed: "Manama")                       // not a typed question: nothing happens
        #expect(!game.isRevealed)
        game.select(game.currentQuestion.correctIndex)
        #expect(game.next() == nil)

        #expect(game.currentQuestion.options == ["True", "False"])
        game.select(1)
        #expect(game.next() == nil)

        game.submit(typed: "   ")                          // empty: keep asking
        game.select(0)                                     // no option to choose
        #expect(!game.isRevealed && game.typedPhase == .answering)
        game.submit(typed: "bahraini dinar ")
        #expect(game.typedPhase == .revealed(answer: "bahraini dinar", isCorrect: true, correct: "Bahraini Dinar"))
        #expect(game.next() == nil)

        #expect(game.typedPhase == .answering)
        game.submit(typed: "Qatar")
        let result = try #require(game.next())
        #expect(result.answers.map(\.isCorrect) == [true, false, true, false])
        #expect(result.answers.map(\.selectedAnswer) == ["Manama", "False", "Bahraini Dinar", "Qatar"])
    }

    @Test("A typed question that runs out of time has no answer")
    func practiceTimeOut() throws {
        let game = PracticeSession(category: .bahrain, difficulty: .easy, timed: true, questions: [try quiz().questions[2]])
        game.timeOut()
        let result = try #require(game.next())
        #expect(result.answers.first?.selectedAnswer == nil)
        #expect(result.correct == 0)
    }

    @Test("Rooms score every type, with the speed bonus")
    func roomGame() throws {
        let game = GameViewModel(questions: try quiz().gameQuestions, timeLimit: 20, playerCount: 1)
        game.submit(typed: "Manama")
        #expect(game.phase == .answering)
        game.select(1)
        game.reveal()
        #expect(game.lastPoints == 150)
        game.nextQuestion()

        game.select(1)
        game.reveal()
        #expect(game.lastPoints == 0)
        game.nextQuestion()

        game.select(0)
        #expect(game.phase == .answering)
        game.submit(typed: "BAHRAINI DINAR")
        #expect(game.typedPhase == .sent("BAHRAINI DINAR"))
        game.reveal()
        #expect(game.score == 300)
        game.nextQuestion()

        #expect(game.typedAnswer == nil)
        game.submit(typed: "Qatar")
        game.reveal()
        #expect(game.typedPhase == .revealed(answer: "Qatar", isCorrect: false, correct: "Bahrain"))
        #expect(game.score == 300)
        #expect(game.answers.map { $0.selected == $0.correct } == [true, false, true, false])
        #expect(game.answers.last?.selected == "Qatar")
    }

    @Test("A room keeps typed questions, and only says which ones have a picture")
    func savedWithRoom() throws {
        let questions = try quiz().gameQuestions
        #expect(questions.map(\.hasPicture) == [false, false, false, true])
        #expect(GameFirebase.questions(from: questions.map { GameFirebase.data(for: $0) }) == questions)
        #expect(QuestionBank.pictures(in: try quiz()) == ["picture": Data([1, 2, 3])])
    }
}
