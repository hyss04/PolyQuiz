//
//  ExplanationProvider.swift
//  PolyQuiz
//
//  Where the "AI Explanation" card gets its text. Practice only depends on
//  this protocol, so the Firebase AI (Gemini) implementation can be
//  added later without touching any screen.
//

import Foundation

/// What the explanation card shows.
enum ExplanationState: Equatable {
    case idle
    case loading
    case ready(String)
    case unavailable
}

/// Where the explanation of an answer comes from.
protocol ExplanationProvider {
    func explanation(for question: QuizQuestion, selectedAnswer: String?) async throws -> String
}

/// Returns the explanation stored on the question after a short delay,
/// so the "Generating explanation…" state is visible during development.
struct SampleExplanationProvider: ExplanationProvider {
    func explanation(for question: QuizQuestion, selectedAnswer: String?) async throws -> String {
        try await Task.sleep(for: .milliseconds(600))
        return question.explanation ?? "No explanation is available for this question."
    }
}
