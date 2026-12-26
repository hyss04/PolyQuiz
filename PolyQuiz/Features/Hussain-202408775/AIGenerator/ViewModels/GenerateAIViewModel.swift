import Foundation
import Combine

@MainActor
final class PolyAIGeneratorViewModel: ObservableObject {
    @Published var topic: String = ""
    @Published var questionCount: Int = 10
    @Published var difficulty: AIDifficultyOption = .medium
    @Published var includeExplanations: Bool = true
    @Published var simulatePartialResult: Bool = true
    @Published var simulateError: Bool = false

    @Published var phase: AIGeneratorPhase = .setup
    @Published var validationMessage: String?
    @Published var questions: [PolyGeneratedQuestion] = []
    @Published var editingQuestion: PolyGeneratedQuestion?
    @Published var pendingDeleteQuestion: PolyGeneratedQuestion?
    @Published var regeneratingQuestionID: UUID?
    @Published var savedToastMessage: String?

    private let service: PolyQuizGenerating
    private var generationTask: Task<Void, Never>?

    init(service: PolyQuizGenerating? = nil) {
        self.service = service ?? MockPolyQuizGeneratorService()
    }

    var usableCount: Int {
        questions.filter(\.isUsable).count
    }

    var selectedCount: Int {
        questions.filter(\.isSelected).count
    }

    var hasPartialResult: Bool {
        !questions.isEmpty && usableCount < questionCount
    }

    func generate() {
        let trimmed = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            validationMessage = "Enter a topic to continue"
            return
        }
        validationMessage = nil
        phase = .generating

        let count = questionCount
        let diff = difficulty
        let exp = includeExplanations
        let partial = simulatePartialResult
        let fail = simulateError

        generationTask = Task {
            do {
                let generated = try await service.generateQuestions(
                    topic: trimmed,
                    count: count,
                    difficulty: diff,
                    includeExplanations: exp,
                    simulatePartial: partial,
                    simulateFailure: fail
                )
                guard !Task.isCancelled else { return }
                questions = generated
                phase = .review
            } catch is CancellationError {
                guard !Task.isCancelled else { return }
                phase = .setup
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

    func regenerateSingleQuestion(id: UUID) {
        guard let idx = questions.firstIndex(where: { $0.id == id }) else { return }
        regeneratingQuestionID = id
        let currentTopic = topic.isEmpty ? "General" : topic

        Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            questions[idx].prompt = "Regenerated: \(currentTopic) question?"
            questions[idx].explanation = includeExplanations ? "Updated AI explanation." : ""
            questions[idx].isUsable = true
            questions[idx].isSelected = true
            questions[idx].isAIGenerated = true
            regeneratingQuestionID = nil
        }
    }

    func saveEditedQuestion(_ updated: PolyGeneratedQuestion) {
        guard let idx = questions.firstIndex(where: { $0.id == updated.id }) else { return }
        questions[idx] = updated
        questions[idx].isUsable = true
    }

    func addSelectedQuestions(onCommit: ([PolyGeneratedQuestion]) -> Void = { _ in }) {
        let chosen = questions.filter(\.isSelected)
        onCommit(chosen)
        savedToastMessage = "\(chosen.count) questions added to quiz."
    }
}
