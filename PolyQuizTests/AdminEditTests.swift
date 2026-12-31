//
//  AdminEditTests.swift
//  PolyQuizTests
//  What an admin can change: the app's own questions, questions in created quizzes and profiles.
//

import Foundation
import Testing
@testable import PolyQuiz

@MainActor
@Suite("Admin edits of questions and profiles")
struct AdminEditTests {
    private let edit = QuestionEdit(prompt: "New text?", options: ["Yes", "No"], correctIndex: 1, explanation: "Because")

    @Test("An edited question keeps its id, level and category")
    func edited() throws {
        let old = try #require(SharedQuestionBank.original.first)
        let new = try #require(edit.applied(to: old))
        #expect(new.id == old.id && new.category == old.category && new.difficulty == old.difficulty)
        #expect(new.prompt == "New text?" && new.options[new.correctIndex] == "No" && new.explanation == "Because")
        // removing keeps the text, so putting it back gives the same question
        var removed = QuestionEdit.removing(old)
        #expect(removed.applied(to: old) == nil)
        removed.isRemoved = false
        #expect(removed.applied(to: old) == old)
        #expect(QuestionEdit(prompt: "Broken", options: [], correctIndex: 3).applied(to: old) == old)
    }

    @Test("Games and ready-made quizzes use the admin's version, and leave out removed questions")
    func games() throws {
        defer { SharedQuestionBank.apply([:]) }
        SharedQuestionBank.apply(["ma-easy-6": edit, "ma-easy-1": QuestionEdit(isRemoved: true)])
        #expect(SharedQuestionBank.all.count == 359)
        #expect(SharedQuestionBank.question("ma-easy-1") == nil)
        #expect(SharedQuestionBank.question("ma-easy-6")?.prompt == "New text?")
        #expect(StarterQuizzes.all.first { $0.title == "Shapes and Angles" }?.questions.first?.prompt == "New text?")
        #expect(StarterQuizzes.all.first { $0.title == "Quick Sums" }?.questions.count == 7)

        var generator = SeededGenerator(seed: "room")
        let game = SharedQuestionBank.pick(.math, .easy, count: 60, using: &generator)
        #expect(game.count == 59 && !game.contains { $0.id == "ma-easy-1" })
    }

    @Test("Editing one question does not change which questions a game gets")
    func sameOrder() {
        defer { SharedQuestionBank.apply([:]) }
        func ids() -> [String] {
            var generator = SeededGenerator(seed: "ABCD")
            return SharedQuestionBank.pick(.sports, .medium, count: 10, using: &generator).map(\.id)
        }
        let before = ids()
        SharedQuestionBank.apply([before[0]: edit])
        #expect(ids() == before)
    }

    @Test("The newest change counts when two admins changed the same question")
    func newest() {
        var later = QuestionEdit(isRemoved: true)
        later.changedAt = edit.changedAt.addingTimeInterval(60)
        #expect(QuestionEdits.combine([["a": later], ["a": edit, "b": edit]]) == ["a": later, "b": edit])
        #expect(QuestionEdits.combine([["a": edit], ["a": later]])["a"] == later)
    }

    @Test("A report finds the app's question by its text, also by the old text after an edit")
    func findBuiltIn() throws {
        defer { SharedQuestionBank.apply([:]) }
        let old = try #require(SharedQuestionBank.original.first)
        let key = ReportStore.key(for: "  \(old.prompt.uppercased()) ")
        #expect(ReportStore.builtInQuestion(key)?.id == old.id)
        SharedQuestionBank.apply([old.id: edit])
        #expect(ReportStore.builtInQuestion(key)?.prompt == "New text?")
        SharedQuestionBank.apply([old.id: .removing(old)])
        #expect(ReportStore.builtInQuestion(key) == nil)
        #expect(ReportStore.builtInQuestion("not a question") == nil)
    }

    @Test("Only the reported question changes in a created quiz, and it is used again")
    func inQuiz() {
        let first = CreatorQuestion(id: "1", text: "Capital of Bahrain?", options: ["Riffa", "Manama"], correctIndex: 0, isFlagged: true)
        let second = CreatorQuestion(id: "2", text: "Other?", options: ["A", "B"], correctIndex: 0)
        let fixed = CreatorQuestion(id: "x", text: "Capital of Bahrain?", options: ["Riffa", "Manama"], correctIndex: 1)
        let list = ReportStore.replacing("capital of bahrain?", with: fixed, in: [first, second])
        #expect(list[0].id == "1" && list[0].correctIndex == 1 && !list[0].isFlagged)
        #expect(list[1] == second)
    }

    @Test("Names an admin can save")
    func names() {
        #expect(AdminAccountsModel.nameError("Sara") == nil)
        #expect(AdminAccountsModel.nameError("   ") != nil)
        #expect(AdminAccountsModel.nameError(String(repeating: "a", count: 31)) != nil)
    }

    @Test("A report card lists every different reason once, the most common first")
    func reasons() {
        let reports = ["Typo", "Wrong answer", "Wrong answer", "Typo", "Wrong answer"].enumerated().map {
            PlayerReport(id: "\($0.offset)", targetID: "q", title: "Q", reason: $0.element,
                         isOpen: true, resolution: "", createdAt: .now)
        }
        #expect(ReportGroup(targetID: "q", title: "Q", reports: reports).reasonsText == "“Wrong answer”, “Typo”")
    }
}
