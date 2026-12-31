//
//  QuestionEdits.swift
//  PolyQuiz
//
//  Lets an admin edit or remove one of the app's own questions without a new version of the app.
//
//  The questions stay in the code. Each admin's changes are saved on their own profile:
//    users/{admin uid}.questionEdits.{question id}   prompt, options, correctIndex, explanation, isRemoved, changedAt
//  Every phone reads the profiles of the admins. Only an admin can make somebody an admin
//  (Firestore rules), so nobody else can change a question.
//

import Foundation
import FirebaseFirestore

/// An admin's change to one built-in question.
struct QuestionEdit: Codable, Equatable {
    var prompt = ""
    var options: [String] = []
    var correctIndex = 0
    var explanation = ""
    var isRemoved = false
    var changedAt = Date.now

    /// Takes the question out of the games. Its text is kept, so an admin can put it back.
    static func removing(_ question: QuizQuestion) -> QuestionEdit {
        QuestionEdit(prompt: question.prompt, options: question.options, correctIndex: question.correctIndex,
                     explanation: question.explanation ?? "", isRemoved: true)
    }

    /// The question with the change. nil when it was removed.
    func applied(to question: QuizQuestion) -> QuizQuestion? {
        if isRemoved { return nil }
        guard !prompt.isEmpty, options.indices.contains(correctIndex) else { return question }
        var changed = question
        changed.prompt = prompt
        changed.options = options
        changed.correctIndex = correctIndex
        changed.explanation = explanation.isEmpty ? nil : explanation
        return changed
    }
}

/// Loads and saves the admins' changes.
enum QuestionEdits {
    private(set) static var current: [String: QuestionEdit] = [:]

    /// When two admins changed the same question, the newest change counts.
    static func combine(_ admins: [[String: QuestionEdit]]) -> [String: QuestionEdit] {
        admins.reduce(into: [:]) { all, edits in
            all.merge(edits) { $0.changedAt > $1.changedAt ? $0 : $1 }
        }
    }

    /// Called when the app opens and when the quiz lists refresh. No connection → nothing changes.
    static func refresh() async {
        guard GameFirebase.isAvailable else { return }
        let admins = Firestore.firestore().collection("users")
            .whereField("userRole", isEqualTo: UserRole.Admin.rawValue)
        guard let snapshot = try? await admins.getDocuments() else { return }
        use(combine(snapshot.documents
            .filter { $0.get("status") as? String == AccountStatus.approved.rawValue }
            .compactMap { $0.get("questionEdits") as? [String: Any] }
            .map { $0.compactMapValues { try? Firestore.Decoder().decode(QuestionEdit.self, from: $0) } }))
    }

    /// Saves a change on the admin's own profile and uses it straight away.
    static func save(_ edit: QuestionEdit, for questionID: String) async throws {
        let uid = try CreatorQuizStore.userID()
        let data = try Firestore.Encoder().encode(edit)
        let document = Firestore.firestore().collection("users").document(uid)
        try await withTimeout(seconds: 10) {
            try await document.updateData([FieldPath(["questionEdits", questionID]): data])
        }
        use(current.merging([questionID: edit]) { $1 })
    }

    /// The id of a question that was removed while it had this text.
    static func removedID(_ matches: (String) -> Bool) -> String? {
        current.first { $0.value.isRemoved && matches($0.value.prompt) }?.key
    }

    /// Puts a removed question back into the games.
    static func putBack(_ questionID: String) async throws {
        guard var edit = current[questionID] else { return }
        edit.isRemoved = false
        edit.changedAt = .now
        try await save(edit, for: questionID)
    }

    private static func use(_ edits: [String: QuestionEdit]) {
        guard edits != current else { return }
        current = edits
        SharedQuestionBank.apply(edits)
    }
}
