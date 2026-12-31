//
//  AppRoute.swift
//  PolyQuiz
//
//  Typed navigation destinations for the Practice tab (see PracticeTab.swift).
//

import Foundation

/// The screens Practice can open.
enum PracticeRoute: Hashable {
    case session(category: QuizCategory, difficulty: QuestionDifficulty, count: Int, timed: Bool)
    /// The quizzes made by Quiz Creators, and one of them being played.
    case quizzes
    case quiz(PlayableQuiz, timed: Bool)
    case result(PracticeResult, quiz: PlayableQuiz?)
    case daily, levelXP, badges
}
