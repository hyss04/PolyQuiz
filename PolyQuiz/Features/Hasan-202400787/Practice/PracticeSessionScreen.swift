//
//  PracticeSessionScreen.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 19/12/2026.
//

import SwiftUI

// Loads the questions from a QuestionProvider, then shows the session.
struct PracticeSessionScreen: View {
    let category: QuizCategory
    let difficulty: QuestionDifficulty
    let timed: Bool
    let count: Int
    let provider: any QuestionProvider
    let onFinish: (PracticeResult) -> Void

    @State private var session: PracticeSession?
    @State private var loadFailed = false

    init(
        category: QuizCategory,
        difficulty: QuestionDifficulty,
        timed: Bool,
        count: Int = 10,
        provider: any QuestionProvider = SharedQuestionProvider(),
        onFinish: @escaping (PracticeResult) -> Void
    ) {
        self.category = category
        self.difficulty = difficulty
        self.timed = timed
        self.count = count
        self.provider = provider
        self.onFinish = onFinish
    }

    var body: some View {
        Group {
            if let session {
                PracticeQuestionView(session: session, onFinish: onFinish)
            } else if loadFailed {
                EmptyStateView(
                    icon: "exclamationmark.triangle",
                    title: "No questions yet",
                    message: "We couldn't find questions for \(category.rawValue) · \(difficulty.rawValue).",
                    actionTitle: "Try again"
                ) {
                    loadFailed = false
                    Task { await load() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.background)
                .pqNavigationBar("Practice")
            } else {
                ProgressView("Loading questions…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.background)
                    .pqNavigationBar("Practice")
            }
        }
        .task { await load() }
    }

    /// Gets the questions and starts the game.
    private func load() async {
        guard session == nil else { return }
        do {
            let questions = try await provider.questions(
                category: category,
                difficulty: difficulty,
                count: count
            )
            guard !questions.isEmpty else {
                loadFailed = true
                return
            }
            session = PracticeSession(
                category: category,
                difficulty: difficulty,
                timed: timed,
                questions: questions
            )
        } catch {
            loadFailed = true
        }
    }
}
