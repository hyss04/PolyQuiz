import Foundation
import Combine

/// Logic of the "Generate with AI" screen.
@MainActor
final class PolyAIGeneratorViewModel: ObservableObject {
    @Published var topic: String = ""
    @Published var category: String = QuizCategory.all.first ?? ""
    @Published var questionCount: Int = 10
    @Published var difficulty: AIDifficultyOption = .medium
    @Published var includeExplanations: Bool = true

    @Published var phase: AIGeneratorPhase = .setup
    @Published var validationMessage: String?
    @Published var questions: [PolyGeneratedQuestion] = []
    @Published var editingQuestion: PolyGeneratedQuestion?
    @Published var pendingDeleteQuestion: PolyGeneratedQuestion?
    @Published var regeneratingQuestionID: UUID?
    @Published var savedMessage: String?
    @Published var errorMessage: String?
    @Published private(set) var isSaving = false
    /// How many of the requested questions came back unusable.
    @Published private(set) var missingCount = 0

    private let service: PolyQuizGenerating
    private let submission: PolyQuizSubmitting
    private var generationTask: Task<Void, Never>?

    init(service: PolyQuizGenerating? = nil, submission: PolyQuizSubmitting? = nil) {
        self.service = service ?? GeminiQuizGeneratorService()
        self.submission = submission ?? FirestoreQuizSubmissionService()
    }

    private var trimmedTopic: String {
        topic.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var selectedCount: Int {
        questions.filter(\.isSelected).count
    }

    /// Checks the form, then asks the AI for the questions.
    func generate() {
        guard !trimmedTopic.isEmpty else {
            validationMessage = "Enter a topic to continue"
            return
        }
        validationMessage = nil
        phase = .generating

        let count = questionCount
        generationTask = Task {
            do {
                let generated = try await service.generateQuestions(
                    topic: trimmedTopic, count: count, difficulty: difficulty,
                    includeExplanations: includeExplanations, avoiding: [])
                guard !Task.isCancelled else { return }
                questions = generated
                missingCount = count - generated.count
                phase = .review
            } catch {
                guard !Task.isCancelled else { return }
                phase = .error(error.localizedDescription)
            }
        }
    }

    func cancelGeneration() {
        generationTask?.cancel()
        generationTask = nil
        phase = .setup
    }

    func toggleSelectAll() {
        let shouldSelect = selectedCount < questions.count
        for idx in questions.indices {
            questions[idx].isSelected = shouldSelect
        }
    }

    func toggleSelection(for id: UUID) {
        guard let idx = questions.firstIndex(where: { $0.id == id }) else { return }
        questions[idx].isSelected.toggle()
    }

    func confirmDelete(_ question: PolyGeneratedQuestion) {
        pendingDeleteQuestion = question
    }

    func performDelete() {
        guard let target = pendingDeleteQuestion else { return }
        questions.removeAll { $0.id == target.id }
        pendingDeleteQuestion = nil
    }

    /// Replaces one question with a new one.
    func regenerateSingleQuestion(id: UUID) async {
        guard regeneratingQuestionID == nil else { return }
        regeneratingQuestionID = id
        defer { regeneratingQuestionID = nil }
        do {
            let new = try await service.generateQuestions(
                topic: trimmedTopic, count: 1, difficulty: difficulty,
                includeExplanations: includeExplanations, avoiding: questions.map(\.prompt))
            // The list can change while waiting, so the position is looked up again.
            guard let replacement = new.first,
                  let idx = questions.firstIndex(where: { $0.id == id }) else { return }
            questions[idx] = replacement
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveEditedQuestion(_ updated: PolyGeneratedQuestion) {
        guard let idx = questions.firstIndex(where: { $0.id == updated.id }) else { return }
        questions[idx] = updated
    }

    /// Sends the selected questions to the admin as one quiz.
    func submitSelected(creatorId: String, creatorName: String, isAdmin: Bool) async {
        guard !isSaving, selectedCount > 0 else { return }
        isSaving = true
        defer { isSaving = false }

        let level = QuestionDifficulty(rawValue: difficulty.rawValue) ?? .medium
        let quiz = Quiz(
            title: trimmedTopic, category: category, difficulty: level,
            creatorId: creatorId, creatorName: creatorName, status: .pending,
            questions: questions.filter(\.isSelected).map {
                QuizQuestion(id: $0.id.uuidString, prompt: $0.prompt, options: $0.options,
                             correctIndex: $0.correctIndex, difficulty: level,
                             explanation: $0.explanation.isEmpty ? nil : $0.explanation,
                             isAIGenerated: $0.isAIGenerated)
            })
        do {
            try await submission.submit(quiz, publishNow: isAdmin)
            savedMessage = isAdmin
                ? "\(quiz.questions.count) questions were published. Players can choose the quiz in Practice, Rooms and Tournaments."
                : "\(quiz.questions.count) questions were sent to the admin for review. Once approved, the quiz can be chosen in Practice, Rooms and Tournaments."
        } catch {
            print("Quiz submission failed: \(error)")
            errorMessage = "The quiz wasn't saved. Check your connection and that your account can create quizzes."
        }
    }
}
