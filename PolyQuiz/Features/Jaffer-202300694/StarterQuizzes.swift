//
//  StarterQuizzes.swift
//  PolyQuiz
//
//  9 ready-made quizzes (3 per category, 8 questions each), so there is always something to choose in
//  Practice, Create Room and tournaments, also before any Quiz Creator has published one.
//  Their questions come from the shared list (Core/Services/Questions), chosen by id.
//

import Foundation

/// Quizzes that come with the app, so there is always something to choose.
enum StarterQuizzes {
    static let creatorName = "PolyQuiz"

    private static func quiz(_ id: String, _ title: String, _ category: QuizCategory,
                             _ difficulty: QuestionDifficulty, _ questionIDs: [String]) -> PlayableQuiz {
        PlayableQuiz(id: "starter-\(id)", title: title, creatorName: creatorName, category: category,
                     difficulty: difficulty, secondsPerQuestion: 15,
                     questions: questionIDs.compactMap { SharedQuestionBank.question($0) })
    }

    static let all: [PlayableQuiz] = [
        // MARK: General Knowledge
        quiz("gk-capitals", "World Capitals", .generalKnowledge, .medium,
             ["gk-easy-3", "gk-easy-10", "gk-medium-1", "gk-medium-2",
              "gk-medium-3", "gk-medium-4", "gk-medium-5", "gk-hard-1"]),
        quiz("gk-records", "World Records", .generalKnowledge, .easy,
             ["gk-easy-1", "gk-easy-14", "gk-easy-16", "gk-easy-17",
              "gk-medium-6", "gk-medium-7", "gk-medium-18", "gk-hard-5"]),
        quiz("gk-people", "People Who Made History", .generalKnowledge, .hard,
             ["gk-medium-11", "gk-medium-12", "gk-medium-14", "gk-medium-16",
              "gk-hard-3", "gk-hard-9", "gk-hard-10", "gk-hard-20"]),

        // MARK: Bahrain
        quiz("bh-today", "Bahrain Today", .bahrain, .easy,
             ["bh-easy-1", "bh-easy-2", "bh-easy-10", "bh-easy-12",
              "bh-easy-16", "bh-easy-19", "bh-medium-8", "bh-medium-11"]),
        quiz("bh-history", "Bahrain Through History", .bahrain, .medium,
             ["bh-easy-5", "bh-medium-1", "bh-medium-2", "bh-medium-3",
              "bh-medium-4", "bh-medium-10", "bh-medium-13", "bh-hard-1"]),
        quiz("bh-nature", "Islands, Desert and Sea", .bahrain, .medium,
             ["bh-easy-7", "bh-easy-9", "bh-easy-11", "bh-easy-13",
              "bh-medium-7", "bh-medium-16", "bh-medium-18", "bh-hard-16"]),

        // MARK: Science
        quiz("sc-space", "Journey Through Space", .science, .medium,
             ["sc-easy-1", "sc-easy-4", "sc-easy-17", "sc-easy-20",
              "sc-medium-6", "sc-medium-13", "sc-medium-15", "sc-hard-12"]),
        quiz("sc-body", "The Human Body", .science, .medium,
             ["sc-easy-6", "sc-easy-10", "sc-medium-3", "sc-medium-7",
              "sc-medium-9", "sc-medium-11", "sc-medium-12", "sc-hard-9"]),
        quiz("sc-elements", "Atoms and Elements", .science, .hard,
             ["sc-medium-2", "sc-medium-4", "sc-medium-16", "sc-medium-20",
              "sc-hard-4", "sc-hard-5", "sc-hard-14", "sc-hard-19"])
    ]
}
