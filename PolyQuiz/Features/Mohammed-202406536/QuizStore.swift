//
//  QuizStore.swift
//  PolyQuiz
//
//  Saves submitted quizzes in Firestore, and lets the admin approve or reject them.
//
//  Firestore layout:
//    quizzes/{id}   title, category, difficulty, secondsPerQuestion, creatorID, creatorName,
//                   status ("Pending" / "Approved" / "Rejected" / "Draft"), rejectionReason,
//                   isAIGenerated, submittedAt, reviewedAt, reviewedBy,
//                   (QuestionBank.swift in Rooms reads the approved ones)
//                   questions: [ { id, prompt, options, correctIndex, explanation, imageData, isFlagged } ]
//

import SwiftUI
import FirebaseAuth
import FirebaseFirestore

// MARK: - Model

enum CreatorQuizStatus: String, CaseIterable {
    case pending = "Pending"
    case approved = "Approved"
    case rejected = "Rejected"
    case draft = "Draft"             // unpublished by the creator
}

/// A quiz saved in Firestore.
struct SubmittedQuiz: Identifiable, Hashable {
    var id: String
    var title: String
    var category: String
    var difficulty: String
    var secondsPerQuestion: Int
    var isAIGenerated: Bool
    var questions: [CreatorQuestion]
    var creatorID: String
    var creatorName: String
    var status: CreatorQuizStatus
    var rejectionReason: String
    var submittedAt: Date
    var reviewedAt: Date?

    /// Used to fill the form again, and for the admin's edits.
    var draft: CreatorDraft {
        CreatorDraft(id: id, name: title,
                  category: CreatorCategory(rawValue: category) ?? .general,
                  difficulty: CreatorDifficulty(rawValue: difficulty) ?? .medium,
                  secondsPerQuestion: secondsPerQuestion,
                  questions: questions,
                  isAIGenerated: isAIGenerated)
    }
}

/// What can go wrong, in words the creator understands.
enum CreatorStoreError: LocalizedError {
    case notLoggedIn, noFirebase, imagesTooBig

    var errorDescription: String? {
        switch self {
        case .notLoggedIn:  "Please log in first."
        case .noFirebase:   "Firebase is not running. Use the simulator or an iPhone, not the Xcode preview."
        case .imagesTooBig: "This quiz has too many images. Remove some and try again."
        }
    }
}

// MARK: - Firestore

enum CreatorQuizStore {
    private static var quizzes: CollectionReference { Firestore.firestore().collection("quizzes") }

    // MARK: Who is using the app

    static func userID() throws -> String {
        guard GameFirebase.isAvailable else { throw CreatorStoreError.noFirebase }
        guard let uid = Auth.auth().currentUser?.uid else { throw CreatorStoreError.notLoggedIn }
        return uid
    }

    // MARK: Creator

    /// Saves the quiz as Pending. Sending an old quiz again replaces the old version.
    /// `publishNow` is for admins: they review quizzes, so their own go live straight away.
    static func submit(_ draft: CreatorDraft, publishNow: Bool = false) async throws {
        _ = try userID()                               // throws if nobody is logged in
        let me = try await GameFirebase.shared.signIn()      // gives my id and profile name

        var draft = draft
        for index in draft.questions.indices { draft.questions[index].isFlagged = false }   // checked again

        var data = try fields(for: draft)
        data["creatorID"] = me.uid
        data["creatorName"] = me.name
        data["status"] = CreatorQuizStatus.pending.rawValue
        data["rejectionReason"] = ""
        data["submittedAt"] = Timestamp(date: .now)
        let saved = data, document = quizzes.document(draft.id)
        // shows an error instead of waiting forever when there is no connection
        try await withTimeout(seconds: 15) { try await document.setData(saved) }
        if publishNow { try await publish(draft.id) }
    }

    /// Admins only (the Firestore rules check it).
    static func publish(_ id: String) async throws {
        let uid = try userID()
        let document = quizzes.document(id)
        try await withTimeout(seconds: 15) {
            try await document.updateData(["status": CreatorQuizStatus.approved.rawValue,
                                           "reviewedBy": uid, "reviewedAt": Timestamp(date: .now)])
        }
    }

    static func unpublish(_ id: String) async throws {
        try await quizzes.document(id).updateData(["status": CreatorQuizStatus.draft.rawValue])
    }

    static func delete(_ id: String) async throws {
        try await quizzes.document(id).delete()
    }

    /// Everything the Create Quiz form can change.
    private static func fields(for draft: CreatorDraft) throws -> [String: Any] {
        var imageBytes = 0
        let questions: [[String: Any]] = draft.questions.map { question in
            var data: [String: Any] = [
                "id": question.id,
                "prompt": question.text,
                "options": question.options,
                "correctIndex": question.correctIndex,
                "isFlagged": question.isFlagged
            ]
            if let explanation = question.explanation { data["explanation"] = explanation }
            if let imageData = question.imageData {
                let small = smallImage(imageData)
                imageBytes += small.count
                data["imageData"] = small
            }
            return data
        }
        // a Firestore document can't be bigger than 1 MB
        guard imageBytes < 800_000 else { throw CreatorStoreError.imagesTooBig }

        return [
            "title": draft.name,
            "category": draft.category.rawValue,
            "difficulty": draft.difficulty.rawValue,
            "secondsPerQuestion": draft.secondsPerQuestion,
            "isAIGenerated": draft.isAIGenerated,
            "questions": questions
        ]
    }

    private static func smallImage(_ data: Data) -> Data {
        // already small: saving it again would only make it blurry
        guard data.count > 60_000, let image = UIImage(data: data) else { return data }
        let scale = min(1, 480 / max(image.size.width, image.size.height, 1))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        return image.preparingThumbnail(of: size)?.jpegData(compressionQuality: 0.5) ?? data
    }

    // MARK: Admin

    /// Saves the decision together with the admin's edits and flags, then notifies the creator.
    /// Returns false when the decision was saved but the notification could not be sent.
    static func review(_ draft: CreatorDraft, creatorID: String,
                       status: CreatorQuizStatus, reason: String) async throws -> Bool {
        let uid = try userID()
        var data = try fields(for: draft)
        data["status"] = status.rawValue
        data["rejectionReason"] = reason
        data["reviewedBy"] = uid
        data["reviewedAt"] = Timestamp(date: .now)
        let saved = data, document = quizzes.document(draft.id)
        try await withTimeout(seconds: 15) { try await document.updateData(saved) }

        do {
            if status == .approved {
                try await notify(creatorID, kind: .quizApproved, title: "Quiz approved",
                                 message: "\(draft.name) is now live for players.")
            } else {
                try await notify(creatorID, kind: .quizRejected, title: "Quiz rejected",
                                 message: "\(draft.name) was rejected: \(reason)")
            }
            return true
        } catch {
            print("The creator could not be notified:", error.localizedDescription)
            return false
        }
    }

    /// Saves an admin's changes to a quiz that is live. It stays live, and the creator is told.
    static func saveEdits(_ draft: CreatorDraft, creatorID: String) async throws {
        let uid = try userID()
        var data = try fields(for: draft)
        data["reviewedBy"] = uid
        data["reviewedAt"] = Timestamp(date: .now)
        let saved = data, document = quizzes.document(draft.id)
        try await withTimeout(seconds: 15) { try await document.updateData(saved) }
        if creatorID != uid {
            try? await notify(creatorID, kind: .general, title: "Quiz edited",
                              message: "An admin changed \(draft.name). It is still live.")
        }
    }

    /// Adds a message to another user's Notifications screen (Yusuf's AppNotification, F2).
    static func notify(_ uid: String, kind: AppNotification.Kind, title: String, message: String) async throws {
        let notification = AppNotification(kind: kind, title: title, message: message)
        let data = try Firestore.Encoder().encode(notification)
        let document = Firestore.firestore().collection("users").document(uid)
            .collection("notifications").document(notification.id)
        try await withTimeout(seconds: 10) { try await document.setData(data) }
    }

    // MARK: Reading

    /// One quiz. nil when it was deleted.
    static func load(_ id: String) async throws -> SubmittedQuiz? {
        let document = quizzes.document(id)
        return quiz(from: try await withTimeout(seconds: 10) { try await document.getDocument() })
    }

    /// Live list. `creatorID` nil = every quiz (admin only).
    static func listen(creatorID: String?,
                       onChange: @escaping (Result<[SubmittedQuiz], Error>) -> Void) -> ListenerRegistration {
        var query: Query = quizzes
        if let creatorID { query = quizzes.whereField("creatorID", isEqualTo: creatorID) }
        return query.addSnapshotListener { snapshot, error in
            if let snapshot {
                let list = snapshot.documents.compactMap { quiz(from: $0) }
                onChange(.success(list.sorted { $0.submittedAt > $1.submittedAt }))
            } else if let error {
                onChange(.failure(error))
            }
        }
    }

    /// A quiz from its Firestore document. Nil when the status is unknown.
    static func quiz(from snapshot: DocumentSnapshot) -> SubmittedQuiz? {
        guard let data = snapshot.data(),
              let status = CreatorQuizStatus(rawValue: data["status"] as? String ?? "") else { return nil }

        let questions = (data["questions"] as? [[String: Any]] ?? []).enumerated().map { index, value in
            CreatorQuestion(id: value["id"] as? String ?? "\(snapshot.documentID)-\(index)",
                         text: value["prompt"] as? String ?? "",
                         options: value["options"] as? [String] ?? [],
                         correctIndex: value["correctIndex"] as? Int ?? 0,
                         explanation: value["explanation"] as? String,
                         imageData: value["imageData"] as? Data,
                         isFlagged: value["isFlagged"] as? Bool ?? false)
        }
        return SubmittedQuiz(id: snapshot.documentID,
                             title: data["title"] as? String ?? "Untitled quiz",
                             category: data["category"] as? String ?? "",
                             difficulty: data["difficulty"] as? String ?? "",
                             secondsPerQuestion: max(5, data["secondsPerQuestion"] as? Int ?? 15),
                             // the AI Generator marks each question instead of the quiz
                             isAIGenerated: data["isAIGenerated"] as? Bool
                                ?? (data["questions"] as? [[String: Any]] ?? [])
                                    .contains { $0["isAIGenerated"] as? Bool == true },
                             questions: questions,
                             creatorID: data["creatorID"] as? String ?? "",
                             creatorName: data["creatorName"] as? String ?? "",
                             status: status,
                             rejectionReason: data["rejectionReason"] as? String ?? "",
                             // the AI Generator saves the date as createdAt
                             submittedAt: ((data["submittedAt"] ?? data["createdAt"]) as? Timestamp)?.dateValue() ?? .now,
                             reviewedAt: (data["reviewedAt"] as? Timestamp)?.dateValue())
    }
}

// MARK: - Live list for My Quizzes and the Review Dashboard

@Observable
final class CreatorQuizList {
    /// A creator loads their own quizzes, an admin loads all of them.
    enum Scope { case mine, everyone }

    var quizzes: [SubmittedQuiz] = []
    var isLoading = false
    var errorMessage: String?

    @ObservationIgnored private var listener: ListenerRegistration?

    /// The screens using this list now. It disconnects when the last one closes.
    @ObservationIgnored private var viewers: Set<String> = []

    /// Starts listening. It counts who is watching, so two screens can share it.
    func start(_ scope: Scope, viewer: String) {
        viewers.insert(viewer)
        // previews have no Firebase, so the list just stays empty there
        guard GameFirebase.isAvailable, listener == nil else { return }
        let uid: String
        do {
            uid = try CreatorQuizStore.userID()
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        isLoading = quizzes.isEmpty
        listener = CreatorQuizStore.listen(creatorID: scope == .mine ? uid : nil) { [weak self] result in
            guard let self else { return }
            self.isLoading = false
            switch result {
            case .success(let list):
                self.quizzes = list
                self.errorMessage = nil
            case .failure(let error):
                self.errorMessage = error.localizedDescription
                self.disconnect()    // so it can connect again next time the screen opens
            }
        }
    }

    func stop(viewer: String) {
        viewers.remove(viewer)
        if viewers.isEmpty { disconnect() }
    }

    private func disconnect() {
        listener?.remove()
        listener = nil
    }

    func quizzes(with status: CreatorQuizStatus) -> [SubmittedQuiz] {
        quizzes.filter { $0.status == status }
    }
}

// MARK: - Small shared views

struct CreatorBadge: View {
    let text: String
    var fill: Color = Theme.surface
    var textColor: Color = Theme.ink

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(textColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(fill, in: .capsule)
            .overlay(Capsule().stroke(Theme.outline, lineWidth: 1))
    }
}

/// Coloured label with the quiz's status.
struct CreatorStatusBadge: View {
    let status: CreatorQuizStatus

    var body: some View {
        switch status {
        case .pending:  CreatorBadge(text: "Pending", fill: Theme.warning, textColor: .black)
        case .approved: CreatorBadge(text: "Approved", fill: Theme.success, textColor: .white)
        case .rejected: CreatorBadge(text: "Rejected", fill: Theme.danger, textColor: .white)
        case .draft:    CreatorBadge(text: "Unpublished")
        }
    }
}

/// Text box with a few lines, for the rejection reason and notes.
struct CreatorNoteField: View {
    let placeholder: String
    @Binding var text: String
    var isError = false

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .font(.subheadline)
            .lineLimit(3...6)
            .padding(12)
            .background(Theme.surface, in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(isError ? Theme.danger : Theme.outline, lineWidth: Theme.border))
    }
}

// MARK: - Sample for previews

extension SubmittedQuiz {
    /// Example quiz for the Xcode previews.
    static func sample(_ status: CreatorQuizStatus) -> SubmittedQuiz {
        SubmittedQuiz(
            id: "sample", title: "Bahrain History", category: "Bahrain", difficulty: "Medium",
            secondsPerQuestion: 20, isAIGenerated: true,
            questions: [
                CreatorQuestion(id: "1", text: "What is the capital of Bahrain?",
                             options: ["Manama", "Muharraq", "Riffa", "Isa Town"], correctIndex: 0),
                CreatorQuestion(id: "2", text: "Which ancient civilization was centred in Bahrain?",
                             options: ["Dilmun", "Babylon", "Sumer", "Akkad"], correctIndex: 0, isFlagged: true),
                CreatorQuestion(id: "3", text: "What is Bahrain's national currency?",
                             options: ["Bahraini Dinar", "Riyal", "Dirham", "Dollar"], correctIndex: 0)
            ],
            creatorID: "", creatorName: "Noor", status: status,
            rejectionReason: status == .rejected ? "Q2 has two correct options. Please fix it and resubmit." : "",
            submittedAt: .now.addingTimeInterval(-7200), reviewedAt: .now.addingTimeInterval(-86400))
    }
}
