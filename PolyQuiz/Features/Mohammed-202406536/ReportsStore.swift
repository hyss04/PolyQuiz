//
//  ReportsStore.swift
//  PolyQuiz
//
//  Created by apple on 29/12/2026.
//

//
//  ReportStore.swift
//  PolyQuiz
//
//  Reports sent by players about a question, a created quiz or another player, reviewed by the admin.
//
//  Firestore layout:
//    reports/{id}   type ("question" / "quiz" / "user"), targetID, title, reason, reporterID,
//                   status ("Open" / "Resolved"), resolution, createdAt
//
//  Other screens only need one of these buttons:
//    ReportQuestionButton(question: "Which city …?")
//    ReportQuizButton(quizID: quiz.id, title: quiz.title)
//    ReportUserButton(userID: player.id, name: player.name)      isCompact: true = only the flag
//

import SwiftUI
import CryptoKit
import FirebaseFirestore

// MARK: - Model

enum ReportType: String {
    case question, quiz, user

    var reasons: [String] {
        switch self {
        case .question: ["Wrong answer", "Typo", "Unclear question", "Offensive"]
        case .quiz:     ["Wrong answers", "Offensive", "Spam or copied", "Wrong category"]
        case .user:     ["Offensive name", "Offensive photo", "Cheating"]
        }
    }
}

/// One report as it is saved in Firestore.
struct PlayerReport: Identifiable, Hashable {
    var id: String
    var targetID: String             // the user or quiz id, or the question text in lowercase
    var title: String                // what the admin sees: the question or the player's name
    var reason: String
    var isOpen: Bool
    var resolution: String
    var createdAt: Date
}

/// All the reports about one question, quiz or player.
struct ReportGroup: Identifiable, Hashable {
    var targetID: String
    var title: String
    var reports: [PlayerReport]      // newest first

    var id: String { targetID }
    var timesText: String { reports.count == 1 ? "1 time" : "\(reports.count) times" }
    var resolution: String { reports.first?.resolution ?? "" }

    /// The reason given most often (the newest one if it is a tie).
    var mainReason: String {
        let counts = Dictionary(grouping: reports, by: \.reason).mapValues(\.count)
        let most = counts.values.max() ?? 0
        return reports.first { counts[$0.reason] == most }?.reason ?? ""
    }

    /// Every different reason, the most common one first: “Typo”, “Wrong answer”
    var reasonsText: String {
        let others = reports.map(\.reason).filter { $0 != mainReason }
        let all = others.reduce(into: [mainReason]) { if !$0.contains($1) { $0.append($1) } }
        return all.map { "“\($0)”" }.joined(separator: ", ")
    }
}

/// A reported question and where it is used.
struct ReportedQuestion: Identifiable, Hashable {
    var group: ReportGroup
    var question: CreatorQuestion
    /// The live quizzes that have it.
    var quizzes: [SubmittedQuiz]
    /// Set when it is one of the app's own questions.
    var builtInID: String?

    var id: String { group.id }
}

// MARK: - Firestore

enum ReportStore {
    private static var reports: CollectionReference { Firestore.firestore().collection("reports") }

    /// One player has one report for each target, so nobody can report the same thing 100 times.
    static func send(_ type: ReportType, targetID: String, title: String, reason: String) async throws {
        let uid = try CreatorQuizStore.userID()
        let hash = SHA256.hash(data: Data("\(type.rawValue)|\(targetID)|\(uid)".utf8))
        let document = reports.document(hash.map { String(format: "%02x", $0) }.joined())
        let data: [String: Any] = [
            "type": type.rawValue,
            "targetID": targetID,
            "title": title,
            "reason": String(reason.prefix(200)),
            "reporterID": uid,
            "status": "Open",
            "resolution": "",
            "createdAt": Timestamp(date: .now)
        ]
        try await withTimeout(seconds: 10) { try await document.setData(data) }
    }

    /// Calls `onChange` now and every time a report of this type changes.
    static func listen(_ type: ReportType,
                       onChange: @escaping (Result<[PlayerReport], Error>) -> Void) -> ListenerRegistration {
        reports.whereField("type", isEqualTo: type.rawValue).addSnapshotListener { snapshot, error in
            if let snapshot {
                onChange(.success(snapshot.documents.map { report(from: $0) }.sorted { $0.createdAt > $1.createdAt }))
            } else if let error {
                onChange(.failure(error))
            }
        }
    }

    /// A report from its Firestore document.
    private static func report(from document: QueryDocumentSnapshot) -> PlayerReport {
        let data = document.data()
        return PlayerReport(id: document.documentID,
                            targetID: data["targetID"] as? String ?? "",
                            title: data["title"] as? String ?? "",
                            reason: data["reason"] as? String ?? "",
                            isOpen: data["status"] as? String == "Open",
                            resolution: data["resolution"] as? String ?? "",
                            createdAt: (data["createdAt"] as? Timestamp)?.dateValue() ?? .now)
    }

    static func resolve(_ group: ReportGroup, resolution: String) async throws {
        let batch = Firestore.firestore().batch()
        for report in group.reports {
            batch.updateData(["status": "Resolved", "resolution": resolution],
                             forDocument: reports.document(report.id))
        }
        try await withTimeout(seconds: 10) { try await batch.commit() }
    }

    // MARK: Questions

    /// The app's own question with this text, with its text of now. The old text is found too,
    /// for reports sent before an edit. nil when it isn't one, or it was removed.
    static func builtInQuestion(_ targetID: String) -> QuizQuestion? {
        SharedQuestionBank.all.first { key(for: $0.prompt) == targetID }
            ?? SharedQuestionBank.original.first { key(for: $0.prompt) == targetID }
                .flatMap { SharedQuestionBank.question($0.id) }
    }

    /// The reported question, so the admin can see and change it. nil when it isn't used any more.
    static func findQuestion(_ group: ReportGroup) async throws -> ReportedQuestion? {
        await QuestionEdits.refresh()
        let builtIn = builtInQuestion(group.targetID)
        let query = Firestore.firestore().collection("quizzes")
            .whereField("status", isEqualTo: CreatorQuizStatus.approved.rawValue)
        let snapshot = try await withTimeout(seconds: 10) { try await query.getDocuments() }
        let quizzes = snapshot.documents.compactMap { CreatorQuizStore.quiz(from: $0) }
            .filter { quiz in quiz.questions.contains { key(for: $0.text) == group.targetID } }

        let inQuiz = quizzes.first?.questions.first { key(for: $0.text) == group.targetID }
        guard let question = inQuiz ?? builtIn.map(CreatorQuestion.init) else { return nil }
        return ReportedQuestion(group: group, question: question, quizzes: quizzes, builtInID: builtIn?.id)
    }

    /// Saves the admin's version everywhere the question is used. The games use it straight away.
    static func editQuestion(_ reported: ReportedQuestion, to edited: CreatorQuestion) async throws {
        for quiz in reported.quizzes {
            var draft = quiz.draft
            draft.questions = replacing(reported.group.targetID, with: edited, in: draft.questions)
            try await CreatorQuizStore.saveEdits(draft, creatorID: quiz.creatorID)
        }
        if let id = reported.builtInID {
            try await QuestionEdits.save(QuestionEdit(prompt: edited.text, options: edited.options,
                                                      correctIndex: edited.correctIndex,
                                                      explanation: edited.explanation ?? ""), for: id)
        }
    }

    /// The same list with the reported question changed. It keeps its id and is used in games again.
    static func replacing(_ targetID: String, with edited: CreatorQuestion,
                          in questions: [CreatorQuestion]) -> [CreatorQuestion] {
        questions.map { question in
            guard key(for: question.text) == targetID else { return question }
            var changed = edited
            changed.id = question.id
            changed.isFlagged = false
            return changed
        }
    }

    /// Takes the question out of games: one of the app's own is removed, and in every approved quiz
    /// it is flagged, so the creator can still fix it. Returns how many places changed.
    static func removeQuestion(_ targetID: String) async throws -> Int {
        let query = Firestore.firestore().collection("quizzes")
            .whereField("status", isEqualTo: CreatorQuizStatus.approved.rawValue)
        let snapshot = try await withTimeout(seconds: 10) { try await query.getDocuments() }

        var changed = 0
        if let builtIn = builtInQuestion(targetID) {
            try await QuestionEdits.save(.removing(builtIn), for: builtIn.id)
            changed += 1
        }
        for document in snapshot.documents {
            var questions = document.get("questions") as? [[String: Any]] ?? []
            let matches = questions.indices.filter { key(for: questions[$0]["prompt"] as? String ?? "") == targetID }
            guard !matches.isEmpty else { continue }
            for index in matches { questions[index]["isFlagged"] = true }

            let updated = questions, reference = document.reference
            try await withTimeout(seconds: 10) { try await reference.updateData(["questions": updated]) }
            changed += 1

            if let creator = document.get("creatorID") as? String {
                let title = document.get("title") as? String ?? "your quiz"
                try? await CreatorQuizStore.notify(
                    creator, kind: .general, title: "Question removed",
                    message: "Players reported a question in \(title), so it is not used in games. Edit the quiz to fix it.")
            }
        }
        return changed
    }

    /// Takes a reported quiz out of the app. The creator sees the reason, and can fix it and send it again.
    /// Returns false when the quiz doesn't exist any more.
    static func unpublishQuiz(_ group: ReportGroup) async throws -> Bool {
        let document = Firestore.firestore().collection("quizzes").document(group.targetID)
        let snapshot = try await withTimeout(seconds: 10) { try await document.getDocument() }
        guard snapshot.exists else { return false }
        let reason = "Players reported it: \(group.mainReason)"
        let reviewer = try CreatorQuizStore.userID()
        try await withTimeout(seconds: 10) {
            try await document.updateData(["status": CreatorQuizStatus.rejected.rawValue, "rejectionReason": reason,
                                           "reviewedBy": reviewer, "reviewedAt": Timestamp(date: .now)])
        }
        if let creator = snapshot.get("creatorID") as? String {
            try? await CreatorQuizStore.notify(creator, kind: .quizRejected, title: "Quiz unpublished",
                                               message: "\(group.title) was taken down. \(reason)")
        }
        return true
    }

    /// The same question always gives the same key, even with other capitals or spaces.
    static func key(for question: String) -> String {
        question.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

// MARK: - Live list for the admin

@Observable
final class ReportListModel {
    private(set) var reports: [PlayerReport] = []
    private(set) var isLoading = false
    var errorMessage: String?

    @ObservationIgnored private let type: ReportType
    @ObservationIgnored private var listener: ListenerRegistration?

    init(_ type: ReportType) {
        self.type = type
    }

    var open: [ReportGroup] { groups(isOpen: true) }
    var resolved: [ReportGroup] { groups(isOpen: false) }

    /// Newest report first.
    private func groups(isOpen: Bool) -> [ReportGroup] {
        Dictionary(grouping: reports.filter { $0.isOpen == isOpen }, by: \.targetID)
            .map { ReportGroup(targetID: $0.key, title: $0.value[0].title, reports: $0.value) }
            .sorted { $0.reports[0].createdAt > $1.reports[0].createdAt }
    }

    /// Starts listening for reports.
    func start() {
        guard GameFirebase.isAvailable, listener == nil else { return }
        isLoading = reports.isEmpty
        errorMessage = nil
        listener = ReportStore.listen(type) { [weak self] result in
            guard let self else { return }
            self.isLoading = false
            switch result {
            case .success(let list):
                self.reports = list
            case .failure(let error):
                self.errorMessage = error.localizedDescription
                self.stop()
            }
        }
    }

    func stop() {
        listener?.remove()
        listener = nil
    }
}

// MARK: - Buttons for the other screens

struct ReportQuestionButton: View {
    let question: String

    var body: some View {
        ReportButton(type: .question, targetID: ReportStore.key(for: question), title: question,
                     label: "Report question")
    }
}

/// Button that reports a quiz.
struct ReportQuizButton: View {
    let quizID: String
    let title: String
    var isCompact = false

    var body: some View {
        ReportButton(type: .quiz, targetID: quizID, title: title, label: "Report quiz", isCompact: isCompact)
    }
}

/// Button that reports a player.
struct ReportUserButton: View {
    let userID: String
    let name: String
    var isCompact = false

    var body: some View {
        ReportButton(type: .user, targetID: userID, title: name, label: "Report player", isCompact: isCompact)
    }
}

/// The flag button both of them use; opens the sheet.
private struct ReportButton: View {
    let type: ReportType
    let targetID: String
    let title: String
    let label: String
    var isCompact = false            // only the flag, for lists

    @State private var showSheet = false
    @State private var isSent = false

    var body: some View {
        Button { showSheet = true } label: {
            Group {
                if isCompact {
                    Image(systemName: isSent ? "checkmark" : "flag")
                        .font(.subheadline)
                } else {
                    Label(isSent ? "Reported" : label, systemImage: isSent ? "checkmark" : "flag")
                        .font(.caption.weight(.semibold))
                }
            }
            .foregroundStyle(isSent ? Color.secondary : Theme.danger)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
            .accessibilityLabel(isSent ? "\(title) reported" : "\(label): \(title)")
        }
        .buttonStyle(.plain)
        .disabled(isSent)
        .sheet(isPresented: $showSheet) {
            ReportSheet(type: type, targetID: targetID, title: title, label: label) { isSent = true }
                .presentationDetents([.medium, .large])
                .presentationBackground(Theme.sheet)
        }
    }
}

/// Asks for the reason and sends the report.
private struct ReportSheet: View {
    let type: ReportType
    let targetID: String
    let title: String
    let label: String
    let onSent: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var reason = ""
    @State private var details = ""
    @State private var isSending = false
    @State private var errorMessage: String?

    /// The player's own words if they wrote some, or the chosen reason.
    private var finalReason: String {
        let text = details.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? reason : text
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(label).font(.headline).padding(.top, 24)
                Text(title).font(.subheadline).foregroundStyle(.secondary)

                GameFlowLayout(spacing: 8) {
                    ForEach(type.reasons, id: \.self) { item in
                        GameChip(title: item, isSelected: reason == item) { reason = item }
                    }
                }

                Text("More details (optional)").font(.caption).foregroundStyle(.secondary)
                CreatorNoteField(placeholder: "What is wrong?", text: $details)

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(Theme.danger)
                }

                Button(isSending ? "Sending..." : "Send report", action: send)
                    .buttonStyle(.gameDestructive)
                    .disabled(finalReason.isEmpty || isSending)
                Button("Cancel") { dismiss() }
                    .buttonStyle(.gameSecondary)
            }
            .padding()
        }
        .presentationDragIndicator(.visible)
    }

    /// Sends the report, or shows why it failed.
    private func send() {
        isSending = true
        errorMessage = nil
        Task {
            do {
                try await ReportStore.send(type, targetID: targetID, title: title, reason: finalReason)
                onSent()
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            isSending = false
        }
    }
}

/// Small rounded button used on the Reports and Accounts cards.
struct AdminPill: View {
    let title: String
    var fill: Color = Theme.surface
    var textColor: Color = Theme.ink
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(textColor)
                .padding(.horizontal, 18)
                .padding(.vertical, 7)
                .background(fill, in: .capsule)
                .overlay(Capsule().stroke(Theme.outline, lineWidth: Theme.border))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

#Preview("Report buttons") {
    VStack {
        ReportQuestionButton(question: "Which city hosts the Bahrain Grand Prix?")
        ReportUserButton(userID: "1", name: "Faisal")
    }
}
