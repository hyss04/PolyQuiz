//
//  PracticeSession.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 19/12/2026.
//
//  State of one practice run: which question we are on, what was picked,
//  the timer, and the final PracticeResult.
//

import Foundation
import Observation

/// One running game: the current question, the answers and the timer.
@Observable
final class PracticeSession {
    /// Practice or the daily challenge.
    enum Mode {
        case practice
        case dailyChallenge
    }

    let mode: Mode
    let category: QuizCategory
    let difficulty: QuestionDifficulty
    let timed: Bool
    let questions: [QuizQuestion]

    private(set) var currentIndex = 0
    private(set) var selectedIndex: Int?
    private(set) var isRevealed = false
    private(set) var timeRemaining: Int
    /// Bumps on every reveal / next, so views can restart `.task(id:)` work.
    private(set) var revision = 0

    private var records: [PracticeResult.Answer] = []
    private var speedBonuses = 0
    /// Wall-clock end of the question, so leaving the screen doesn't pause the timer.
    private var deadline = Date()

    init(
        category: QuizCategory,
        difficulty: QuestionDifficulty,
        timed: Bool,
        questions: [QuizQuestion],
        mode: Mode = .practice
    ) {
        self.mode = mode
        self.category = category
        self.difficulty = difficulty
        self.timed = timed
        // Shuffle each question's options so the answer isn't always in the same spot.
        let shuffled = questions.map { Self.shuffledOptions($0) }
        self.questions = shuffled
        self.timeRemaining = shuffled.first?.timeLimitSeconds ?? 0
        self.deadline = Date().addingTimeInterval(Double(timeRemaining))
    }

    // MARK: Read

    /// Small label above the progress bar.
    var subtitle: String {
        mode == .dailyChallenge
            ? "Daily Challenge"
            : "\(category.rawValue) · \(difficulty.rawValue)"
    }

    var total: Int { questions.count }
    var currentQuestion: QuizQuestion { questions[currentIndex] }
    var isLast: Bool { currentIndex == questions.count - 1 }
    var answeredCount: Int { records.count }
    var correctCount: Int { records.filter(\.isCorrect).count }

    var selectedAnswer: String? {
        guard let selectedIndex, currentQuestion.options.indices.contains(selectedIndex) else { return nil }
        return currentQuestion.options[selectedIndex]
    }

    func state(forOption index: Int) -> AnswerState {
        guard isRevealed else { return .idle }
        if index == currentQuestion.correctIndex { return .correct }
        if index == selectedIndex { return .wrong }
        return .dimmed
    }

    // MARK: Actions

    func select(_ index: Int) {
        guard !isRevealed, currentQuestion.options.indices.contains(index) else { return }
        tick()
        if timed, timeRemaining == 0 { return timeOut() }
        selectedIndex = index
        let isCorrect = index == currentQuestion.correctIndex
        if timed, isCorrect, timeRemaining * 2 >= currentQuestion.timeLimitSeconds {
            speedBonuses += 1
        }
        reveal()
    }

    /// Called when the timer reaches zero with no answer chosen.
    func timeOut() {
        guard !isRevealed else { return }
        selectedIndex = nil
        reveal()
    }

    func tick() {
        guard timed, !isRevealed, timeRemaining > 0 else { return }
        timeRemaining = max(Int(deadline.timeIntervalSinceNow.rounded(.up)), 0)
    }

    /// Moves to the next question. Returns the final result after the last one.
    func next() -> PracticeResult? {
        guard isRevealed else { return nil }
        if isLast { return makeResult() }

        currentIndex += 1
        selectedIndex = nil
        isRevealed = false
        timeRemaining = currentQuestion.timeLimitSeconds
        deadline = Date().addingTimeInterval(Double(timeRemaining))
        revision += 1
        return nil
    }

    // MARK: Private

    private func reveal() {
        let question = currentQuestion
        records.append(
            PracticeResult.Answer(
                id: question.id,
                prompt: question.prompt,
                correctAnswer: question.options[question.correctIndex],
                selectedAnswer: selectedAnswer,
                explanation: question.explanation
            )
        )
        isRevealed = true
        revision += 1
    }

    /// Works out the score, the XP and the next level.
    private func makeResult() -> PracticeResult {
        let correct = correctCount
        let fraction = records.isEmpty ? 0 : Double(correct) / Double(records.count)
        return PracticeResult(
            category: category,
            difficulty: difficulty,
            timed: timed,
            answers: records,
            xpEarned: PracticeEngine.xpEarned(correct: correct, speedBonuses: speedBonuses),
            nextDifficulty: PracticeEngine.nextDifficulty(after: difficulty, scoreFraction: fraction)
        )
    }

    private static func shuffledOptions(_ question: QuizQuestion) -> QuizQuestion {
        guard question.options.indices.contains(question.correctIndex) else { return question }
        let correct = question.options[question.correctIndex]
        var copy = question
        copy.options = question.options.shuffled()
        copy.correctIndex = copy.options.firstIndex(of: correct) ?? question.correctIndex
        return copy
    }
}
