import Testing
@testable import PolyQuiz

@MainActor
struct AIGeneratorTests {
    private final class FakeGenerator: PolyQuizGenerating {
        var result: [PolyGeneratedQuestion] = []
        func generateQuestions(topic: String, count: Int, difficulty: AIDifficultyOption,
                               includeExplanations: Bool, avoiding: [String]) async throws -> [PolyGeneratedQuestion] {
            guard !result.isEmpty else { throw PolyQuizGeneratorError.requestFailed }
            return result
        }
    }

    private final class FakeSubmission: PolyQuizSubmitting {
        var saved: [Quiz] = []
        var published = false
        func submit(_ quiz: Quiz, publishNow: Bool) async throws { saved.append(quiz); published = publishNow }
    }

    private func question(_ prompt: String, selected: Bool = true) -> PolyGeneratedQuestion {
        PolyGeneratedQuestion(prompt: prompt, options: ["1", "2", "3", "4"], correctIndex: 2,
                              explanation: "", isSelected: selected)
    }

    @Test func unusableQuestionsAreDropped() {
        let json = """
        {"questions":[
          {"prompt":"Good?","options":["a","b","c","d"],"correctIndex":3,"explanation":"Yes"},
          {"prompt":"Same options","options":["a","a","c","d"],"correctIndex":0,"explanation":""},
          {"prompt":"Three options","options":["a","b","c"],"correctIndex":0,"explanation":""},
          {"prompt":"Bad index","options":["a","b","c","d"],"correctIndex":4,"explanation":""}
        ]}
        """
        let result = GeminiQuizGeneratorService.questions(from: json, count: 10, includeExplanations: true)
        #expect(result.map(\.prompt) == ["Good?"])
        #expect(result.first?.correctIndex == 3)
        #expect(GeminiQuizGeneratorService.questions(from: "not json", count: 1, includeExplanations: true).isEmpty)
    }

    @Test func emptyTopicIsRejected() {
        let model = PolyAIGeneratorViewModel(service: FakeGenerator(), submission: FakeSubmission())
        model.topic = "   "
        model.generate()
        #expect(model.validationMessage != nil)
        #expect(model.phase == .setup)
    }

    @Test func onlySelectedQuestionsAreSentAsPending() async {
        let submission = FakeSubmission()
        let model = PolyAIGeneratorViewModel(service: FakeGenerator(), submission: submission)
        model.topic = " Pearls "
        model.category = "Bahrain"
        model.questions = [question("A"), question("B", selected: false)]
        await model.submitSelected(creatorId: "u1", creatorName: "Sara", isAdmin: false)
        #expect(!submission.published)
        let quiz = submission.saved.first
        #expect(quiz?.title == "Pearls")
        #expect(quiz?.status == .pending)
        #expect(quiz?.creatorId == "u1")
        #expect(quiz?.questions.map(\.prompt) == ["A"])
        #expect(quiz?.questions.first?.isAIGenerated == true)
    }

    @Test func anAdminsQuizIsPublishedAtOnce() async {
        let submission = FakeSubmission()
        let model = PolyAIGeneratorViewModel(service: FakeGenerator(), submission: submission)
        model.questions = [question("A")]
        await model.submitSelected(creatorId: "admin", creatorName: "Admin", isAdmin: true)
        #expect(submission.published)
        #expect(model.savedMessage?.contains("published") == true)
    }

    @Test func regenerateReplacesOneQuestion() async {
        let service = FakeGenerator()
        let model = PolyAIGeneratorViewModel(service: service, submission: FakeSubmission())
        model.questions = [question("A"), question("B")]
        await model.regenerateSingleQuestion(id: model.questions[0].id)
        #expect(model.errorMessage != nil)
        #expect(model.questions.map(\.prompt) == ["A", "B"])
        service.result = [question("New")]
        await model.regenerateSingleQuestion(id: model.questions[0].id)
        #expect(model.questions.map(\.prompt) == ["New", "B"])
    }
}
