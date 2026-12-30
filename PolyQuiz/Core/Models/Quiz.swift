//
//  Quiz.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import Foundation

/// Where a quiz is in the admin review.
enum QuizReviewStatus: String, Codable, CaseIterable, Identifiable {
    case draft = "Draft"
    case pending = "Pending"
    case approved = "Approved"
    case rejected = "Rejected"

    var id: String { rawValue }
}

/// A quiz with its questions.
struct Quiz: Identifiable, Codable, Hashable {
    let id: String
    var title: String
    var category: String
    var difficulty: QuestionDifficulty
    var creatorId: String
    var creatorName: String
    var status: QuizReviewStatus
    var reviewNote: String?
    var questions: [QuizQuestion]
    var createdAt: Date

    init(
        id: String = UUID().uuidString,
        title: String,
        category: String,
        difficulty: QuestionDifficulty = .medium,
        creatorId: String,
        creatorName: String,
        status: QuizReviewStatus = .draft,
        reviewNote: String? = nil,
        questions: [QuizQuestion] = [],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.difficulty = difficulty
        self.creatorId = creatorId
        self.creatorName = creatorName
        self.status = status
        self.reviewNote = reviewNote
        self.questions = questions
        self.createdAt = createdAt
    }
}
