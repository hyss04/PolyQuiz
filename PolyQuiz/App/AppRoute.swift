//
//  AppRoute.swift
//  PolyQuiz
//
//  Typed navigation destinations for the Practice tab (see PracticeTab.swift).
//

import Foundation

enum PracticeRoute: Hashable {
    case session(category: QuizCategory, difficulty: QuestionDifficulty, timed: Bool)
    case result(PracticeResult)
    case daily, levelXP, badges
}
