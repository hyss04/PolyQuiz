import Foundation
import FirebaseAILogic

/// Makes questions. A protocol, so tests and previews can use a fake one.
protocol PolyQuizGenerating {
    /// Returns only questions that can be played, so the list can be shorter than `count`.
    /// `avoiding` holds prompts the user already has.
    func generateQuestions(
        topic: String,
        count: Int,
        difficulty: AIDifficultyOption,
        includeExplanations: Bool,
        avoiding: [String]
    ) async throws -> [PolyGeneratedQuestion]
}

/// What can go wrong, in words the user understands.
enum PolyQuizGeneratorError: LocalizedError {
    case noUsableQuestions
    case requestFailed

    /// The text shown in the app.
    var errorDescription: String? {
        switch self {
        case .noUsableQuestions: "No usable questions came back. Try a clearer topic."
        case .requestFailed:
            #if DEBUG
            "The AI didn't answer. Check your connection. On a new simulator, its App Check debug token must be added in Firebase first (see the README)."
            #else
            "The AI didn't answer. Check your connection and try again in a moment."
            #endif
        }
    }
}

/// Generates questions with Gemini through Firebase AI Logic. The API key stays on Firebase's side.
final class GeminiQuizGeneratorService: PolyQuizGenerating {
    static let modelName = "gemini-3.5-flash-lite"

    /// Asks Gemini for the questions and drops the ones that can't be played.
    func generateQuestions(
        topic: String,
        count: Int,
        difficulty: AIDifficultyOption,
        includeExplanations: Bool,
        avoiding: [String]
    ) async throws -> [PolyGeneratedQuestion] {
        let model = FirebaseAI.firebaseAI(backend: .googleAI()).generativeModel(
            modelName: Self.modelName,
            // Quiz questions don't need long reasoning, and less of it gives a faster answer.
            generationConfig: GenerationConfig(responseMIMEType: "application/json", responseSchema: Self.schema,
                                               thinkingConfig: ThinkingConfig(thinkingLevel: .low)),
            requestOptions: RequestOptions(timeout: 60)
        )
        let prompt = Self.prompt(topic: topic, count: count, difficulty: difficulty,
                                 includeExplanations: includeExplanations, avoiding: avoiding)

        let text: String
        do {
            text = try await model.generateContent(prompt).text ?? ""
        } catch {
            print("AI generator request failed: \(error)")
            throw PolyQuizGeneratorError.requestFailed
        }

        let questions = Self.questions(from: text, count: count, includeExplanations: includeExplanations)
        guard !questions.isEmpty else { throw PolyQuizGeneratorError.noUsableQuestions }
        return questions
    }

    /// The JSON format the AI has to answer in.
    private static var schema: Schema {
        .object(properties: [
            "questions": .array(items: .object(properties: [
                "prompt": .string(),
                "options": .array(items: .string()),
                "correctIndex": .integer(),
                "explanation": .string()
            ]))
        ])
    }

    /// The text that is sent to the AI.
    static func prompt(topic: String, count: Int, difficulty: AIDifficultyOption,
                       includeExplanations: Bool, avoiding: [String]) -> String {
        var lines = [
            "Write \(count) \(difficulty.rawValue.lowercased()) multiple-choice quiz questions about the topic below.",
            "Topic: \(topic)",
            "Write in the same language as the topic.",
            "Each question has exactly 4 different short options and only one correct answer.",
            "correctIndex is the position of the correct option, from 0 to 3. Vary it between questions.",
            "Use only well-known facts. Keep each question under 140 characters.",
            includeExplanations ? "explanation is one short sentence." : "Leave explanation empty."
        ]
        if !avoiding.isEmpty {
            lines.append("Ask about a different fact than every question in this list, even with other words:\n" + avoiding.map { "- \($0)" }.joined(separator: "\n"))
        }
        return lines.joined(separator: "\n")
    }

    /// Reads the JSON answer and drops questions that can't be played.
    static func questions(from json: String, count: Int, includeExplanations: Bool) -> [PolyGeneratedQuestion] {
        guard let answer = try? JSONDecoder().decode(Answer.self, from: Data(json.utf8)) else { return [] }
        return answer.questions.compactMap { item -> PolyGeneratedQuestion? in
            let prompt = item.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
            let options = item.options.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard !prompt.isEmpty, options.count == 4, Set(options).count == 4,
                  !options.contains(""), options.indices.contains(item.correctIndex) else { return nil }
            return PolyGeneratedQuestion(prompt: prompt, options: options, correctIndex: item.correctIndex,
                                         explanation: includeExplanations ? (item.explanation ?? "") : "")
        }
        .prefix(count)
        .map { $0 }
    }

    /// The AI's answer as JSON.
    private struct Answer: Decodable {
        /// One question in the answer.
        struct Item: Decodable {
            let prompt: String
            let options: [String]
            let correctIndex: Int
            let explanation: String?
        }
        let questions: [Item]
    }
}
