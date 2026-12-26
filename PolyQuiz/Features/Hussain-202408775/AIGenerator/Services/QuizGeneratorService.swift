import Foundation

protocol PolyQuizGenerating {
    func generateQuestions(
        topic: String,
        count: Int,
        difficulty: AIDifficultyOption,
        includeExplanations: Bool,
        simulatePartial: Bool,
        simulateFailure: Bool
    ) async throws -> [PolyGeneratedQuestion]
}

final class MockPolyQuizGeneratorService: PolyQuizGenerating {
    func generateQuestions(
        topic: String,
        count: Int,
        difficulty: AIDifficultyOption,
        includeExplanations: Bool,
        simulatePartial: Bool,
        simulateFailure: Bool
    ) async throws -> [PolyGeneratedQuestion] {
        try await Task.sleep(nanoseconds: 400_000_000)
        if simulateFailure {
            throw NSError(domain: "PolyQuiz.AI", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Couldn't generate questions. Check your connection and try again."
            ])
        }

        let usableCount = simulatePartial ? max(1, Int(Double(count) * 0.7)) : count
        var items: [PolyGeneratedQuestion] = []

        for i in 1...count {
            let isUsable = i <= usableCount
            let promptText = "Q\(i): Key concept in \(topic) (\(difficulty.rawValue))?"
            let expText = includeExplanations
                ? "Explanation based on \(topic) and \(difficulty.rawValue.lowercased()) level."
                : ""

            items.append(
                PolyGeneratedQuestion(
                    prompt: promptText,
                    options: ["Option A", "Option B", "Option C", "Option D"],
                    correctIndex: 0,
                    explanation: expText,
                    isSelected: isUsable,
                    isAIGenerated: true,
                    isUsable: isUsable
                )
            )
        }
        return items
    }
}
