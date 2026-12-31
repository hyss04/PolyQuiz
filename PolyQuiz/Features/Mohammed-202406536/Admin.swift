//
//  Admin.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import SwiftUI

// MARK: - Review Dashboard

struct ReviewDashboardView: View {
    /// The quizzes to show.
    enum Filter: Hashable, CaseIterable { case pending, approved, rejected }

    var pendingCount = 0
    var onLogout: () -> Void = {}

    @State private var filter: Filter = .pending
    @State private var model = CreatorQuizList()
    @State private var opened: SubmittedQuiz?
    @State private var tournaments = AdminTournamentsModel()
    @State private var accounts = AdminAccountsModel()
    @State private var quizReports = ReportListModel(.quiz)
    @State private var questionReports = ReportListModel(.question)
    @State private var userReports = ReportListModel(.user)

    private var shown: [SubmittedQuiz] {
        switch filter {
        case .pending:  model.quizzes(with: .pending)
        case .approved: model.quizzes(with: .approved)
        case .rejected: model.quizzes(with: .rejected)
        }
    }

    /// Previews have no Firebase, so they show the number passed in.
    private var pendingNumber: Int {
        GameFirebase.isAvailable ? model.quizzes(with: .pending).count : pendingCount
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                GameSegmented(options: Filter.allCases, selection: $filter) { filterTitle($0) }

                if let message = model.errorMessage {
                    Text(message).font(.subheadline).foregroundStyle(Theme.danger)
                } else if model.isLoading {
                    ProgressView().padding(.vertical, 40)
                } else if shown.isEmpty {
                    if filter == .pending {
                        emptyState.padding(.vertical, 24)
                    } else {
                        Text("No quizzes here yet")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 40)
                    }
                } else {
                    ForEach(shown) { quiz in
                        Button { opened = quiz } label: { row(quiz) }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens the quiz for review")
                    }
                }

                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        NavigationLink(title("Reports", quizReports.open.count + questionReports.open.count + userReports.open.count)) {
                            ReportsView()
                        }
                        NavigationLink(title("Accounts", accounts.requestCount)) {
                            AdminAccountsView()
                        }
                    }
                    NavigationLink(title("Tournament requests", tournaments.waiting.count)) { AdminTournamentsView() }
                }
                .buttonStyle(.gameSecondary)
                .padding(.top, 8)
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar("Review Dashboard")
        .navigationDestination(item: $opened) { QuizReviewView(quiz: $0) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Log out", action: onLogout)
                    .font(.subheadline.weight(.semibold))
                    .tint(.white)
            }
        }
        .onAppear {
            model.start(.everyone, viewer: "dashboard")
            accounts.start(viewer: "dashboard")
            tournaments.start()
            [quizReports, questionReports, userReports].forEach { $0.start() }
        }
        .onDisappear {
            model.stop(viewer: "dashboard")
            accounts.stop(viewer: "dashboard")
            tournaments.stop()
            [quizReports, questionReports, userReports].forEach { $0.stop() }
        }
    }

    /// "Accounts (2)" when 2 things are waiting for the admin.
    private func title(_ name: String, _ count: Int) -> String {
        count == 0 ? name : "\(name) (\(count))"
    }

    private func filterTitle(_ filter: Filter) -> String {
        switch filter {
        case .pending:  "Pending (\(pendingNumber))"
        case .approved: "Approved"
        case .rejected: "Rejected"
        }
    }

    /// One quiz in the list; opens the review.
    private func row(_ quiz: SubmittedQuiz) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(quiz.title).font(.subheadline.bold())
                Text("By \(quiz.creatorName) · \(quiz.questions.count) questions · \(quiz.submittedAt.formatted(.relative(presentation: .numeric, unitsStyle: .narrow)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(quiz.status == .pending ? "Review" : "View")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Theme.surface, in: .capsule)
                .overlay(Capsule().stroke(Theme.outline, lineWidth: Theme.border))
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .pqCard()
        .accessibilityElement(children: .combine)
    }

    /// Shown when no quiz has the chosen status.
    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(Theme.success)
                .frame(width: 110, height: 110)
                .background(Theme.highlight, in: .circle)
                .overlay(Circle().stroke(Theme.outline, lineWidth: Theme.border))
                .background(Circle().fill(Theme.shadow).offset(x: 3, y: 4))
                .padding(.bottom, 16)

            Text("All caught up")
                .font(.title2.bold())
                .foregroundStyle(Theme.ink)

            Text("New quiz submissions will appear here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Review one quiz

/// A waiting quiz is approved or rejected here. A live one can be edited, taken down or deleted.
struct QuizReviewView: View {
    @Environment(\.dismiss) private var dismiss

    private let creatorName: String
    private let creatorID: String
    private let isLive: Bool
    private let original: CreatorDraft
    /// Told what was done ("Quiz edited"), so Reports can close the report.
    private let onHandled: (String) -> Void
    /// The admin's edits and flags stay here until a decision is sent.
    @State private var draft: CreatorDraft
    @State private var reason: String
    @State private var reasonMissing = false
    @State private var editingQuestion: CreatorQuestion?
    @State private var showReject = false
    @State private var showSendBack = false
    @State private var confirmDelete = false
    @State private var isSaving = false
    @State private var isDone = false
    @State private var banner: GameBanner?

    init(quiz: SubmittedQuiz, onHandled: @escaping (String) -> Void = { _ in }) {
        isLive = quiz.status == .approved
        original = quiz.draft
        self.onHandled = onHandled
        creatorName = quiz.creatorName
        creatorID = quiz.creatorID
        _draft = State(initialValue: quiz.draft)
        _reason = State(initialValue: quiz.rejectionReason)
    }

    private var reasonText: String { reason.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var flaggedNames: String {
        draft.questions.enumerated()
            .filter { $0.element.isFlagged }
            .map { "Q\($0.offset + 1)" }
            .joined(separator: ", ")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("\(draft.name) · \(draft.questions.count) questions")
                        .font(.subheadline.bold())
                    Spacer()
                    if draft.isAIGenerated {
                        CreatorBadge(text: "AI-generated", fill: Theme.warning, textColor: .black)
                    }
                }

                ForEach(Array(draft.questions.enumerated()), id: \.element.id) { index, question in
                    questionCard(index: index, question: question)
                }

                reasonField
                buttons
            }
            .foregroundStyle(Theme.ink)
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .gameNavBar("Review Quiz")
        .gameBanner($banner)
        .sheet(item: $editingQuestion) { question in
            AddQuestionView(editing: question) { saved in
                if let index = draft.questions.firstIndex(where: { $0.id == saved.id }) {
                    draft.questions[index] = saved
                }
            }
            .presentationDetents([.large])
            .presentationBackground(Theme.sheet)
        }
        .alert("Delete this quiz?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive, action: delete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("\(draft.name) will be deleted for good. This can't be undone.")
        }
        .sheet(isPresented: $showReject) {
            rejectSheet.presentationDetents([.height(280)]).presentationBackground(Theme.sheet)
        }
        .sheet(isPresented: $showSendBack) {
            sendBackSheet.presentationDetents([.height(400), .large]).presentationBackground(Theme.sheet)
        }
    }

    // MARK: Questions

    private func questionCard(index: Int, question: CreatorQuestion) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Q\(index + 1)").font(.caption).foregroundStyle(.secondary)
                Text(question.text).font(.subheadline.bold())
            }

            if let data = question.imageData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 140)
                    .accessibilityLabel("Question image")
            }

            Text(optionsText(question))
                .font(.caption)
                .foregroundStyle(.secondary)

            if let explanation = question.explanation, !explanation.isEmpty {
                Text("Explanation: \(explanation)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                pill("OK", fill: question.isFlagged ? Theme.surface : Theme.success,
                     textColor: question.isFlagged ? Theme.ink : .white, isSelected: !question.isFlagged) {
                    draft.questions[index].isFlagged = false
                }
                pill("Flag", fill: question.isFlagged ? Theme.warning : Theme.surface,
                     textColor: question.isFlagged ? .black : Theme.ink, isSelected: question.isFlagged) {
                    draft.questions[index].isFlagged = true
                }
                pill("Edit", fill: Theme.surface, textColor: Theme.ink, isSelected: false) {
                    editingQuestion = question
                }
                if draft.questions.count > 1 {
                    pill("Remove", fill: Theme.surface, textColor: Theme.danger, isSelected: false) {
                        withAnimation { draft.questions.removeAll { $0.id == question.id } }
                    }
                    .accessibilityLabel("Remove question \(index + 1)")
                }
            }
            .disabled(isSaving || isDone)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pqCard(shadow: false)
    }

    /// "A. Manama ✓   B. Muharraq   C. Riffa"
    private func optionsText(_ question: CreatorQuestion) -> String {
        if question.options.count == 1 { return "Answer: \(question.options[0])" }
        let letters = ["A", "B", "C", "D"]
        return question.options.enumerated().map { index, option in
            let letter = letters.indices.contains(index) ? letters[index] : "\(index + 1)"
            return "\(letter). \(option)" + (index == question.correctIndex ? " ✓" : "")
        }
        .joined(separator: "   ")
    }

    /// One rounded button of the filter.
    private func pill(_ title: String, fill: Color, textColor: Color, isSelected: Bool,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(textColor)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(fill, in: .capsule)
                .overlay(Capsule().stroke(Theme.outline, lineWidth: Theme.border))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Reason and buttons

    private var reasonField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(isLive ? "Reason (required to take the quiz down)" : "Reason for rejection (required if rejecting)")
                .font(.caption)
                .foregroundStyle(.secondary)
            CreatorNoteField(placeholder: "Write the reason here...", text: $reason, isError: reasonMissing)
                .onChange(of: reason) { reasonMissing = false }
            if reasonMissing {
                Label("Please write a reason", systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(Theme.danger)
            }
        }
        .disabled(isSaving || isDone)
    }

    /// Approve, Edit and Reject.
    private var buttons: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                if isLive {
                    Button(isSaving ? "Saving..." : "Save", action: saveEdits)
                        .buttonStyle(.gamePrimary)
                        .disabled(draft == original)
                } else {
                    Button(isSaving ? "Saving..." : "Approve", action: approveTapped)
                        .buttonStyle(.gamePrimary)
                }

                NavigationLink("Edit") {
                    QuizCreator(editing: draft, onSave: { draft = $0 })
                }
                .buttonStyle(.gameSecondary)

                Button(action: rejectTapped) {
                    Text(isLive ? "Take down" : "Reject").foregroundStyle(Theme.danger)
                }
                .buttonStyle(.gameSecondary)
            }
            .disabled(isSaving || isDone)

            Button("Delete quiz") { confirmDelete = true }
                .buttonStyle(.gameDestructive)
                .disabled(isSaving || isDone)

            Text(isLive ? "Nothing changes for players until you tap Save. Flagged questions are not used in games."
                        : "The creator is notified of the decision")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    private func approveTapped() {
        // a quiz with flagged questions goes back to the creator instead
        if draft.questions.contains(where: \.isFlagged) {
            showSendBack = true
        } else {
            decide(.approved, reason: "")
        }
    }

    private func rejectTapped() {
        guard !reasonText.isEmpty else {
            reasonMissing = true
            banner = GameBanner(title: isLive ? "Reason required" : "Reason required to reject",
                                message: isLive ? "Write why the quiz is taken down."
                                                : "Write why the quiz was rejected.", style: .error)
            return
        }
        showReject = true
    }

    /// Saves the changes to a live quiz; players can keep choosing it.
    private func saveEdits() {
        finish("Quiz edited", GameBanner(title: "Quiz saved", message: "New games use your version.")) {
            try await CreatorQuizStore.saveEdits(draft, creatorID: creatorID)
        }
    }

    private func delete() {
        finish("Quiz deleted", GameBanner(title: "Quiz deleted")) {
            try await CreatorQuizStore.delete(draft.id)
            try? await CreatorQuizStore.notify(creatorID, kind: .general, title: "Quiz deleted",
                                               message: "An admin deleted \(draft.name).")
        }
    }

    /// Does the work, shows the banner and goes back.
    private func finish(_ resolution: String, _ success: GameBanner, _ work: @escaping () async throws -> Void) {
        isSaving = true
        Task {
            do {
                try await work()
                onHandled(resolution)
                isDone = true
                banner = success
                try? await Task.sleep(for: .seconds(1.8))      // time to read the banner
                dismiss()
            } catch {
                banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            }
            isSaving = false
        }
    }

    /// Saves the decision and closes the sheet.
    private func decide(_ status: CreatorQuizStatus, reason: String) {
        showReject = false
        showSendBack = false
        isSaving = true
        Task {
            do {
                let notified = try await CreatorQuizStore.review(draft, creatorID: creatorID,
                                                                 status: status, reason: reason)
                onHandled(status == .approved ? "Quiz approved" : "Quiz taken down")
                isDone = true
                banner = GameBanner(title: notified ? "Decision sent to the creator" : "Decision saved",
                                    message: notified ? "\(draft.name) was \(status == .approved ? "approved" : "sent back")."
                                                      : "The creator will see it in My Quizzes, but no notification was sent.",
                                    style: notified ? .success : .warning)
                try? await Task.sleep(for: .seconds(1.8))      // time to read the banner
                dismiss()
            } catch {
                banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            }
            isSaving = false
        }
    }

    // MARK: Sheets

    private var rejectSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isLive ? "Take this quiz down?" : "Reject this quiz?")
                .font(.headline)
                .padding(.top, 24)
            Text("\(creatorName) will be notified with your reason.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button(isLive ? "Take down" : "Reject") { decide(.rejected, reason: reasonText) }
                .buttonStyle(.gameDestructive)
            Button("Cancel") { showReject = false }
                .buttonStyle(.gameSecondary)
        }
        .padding()
        .presentationDragIndicator(.visible)
    }

    /// Sheet where the admin writes what must change.
    private var sendBackSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Send back to creator")
                .font(.headline)
                .padding(.top, 24)
            CreatorBadge(text: "Flagged: \(flaggedNames)", fill: Theme.warning, textColor: .black)
            Text("Note for the creator")
                .font(.caption)
                .foregroundStyle(.secondary)
            CreatorNoteField(placeholder: "What should be fixed?", text: $reason)
            Spacer()
            Button("Send back") { decide(.rejected, reason: reasonText) }
                .buttonStyle(.gamePrimary)
                .disabled(reasonText.isEmpty)
            Button("Cancel") { showSendBack = false }
                .buttonStyle(.gameSecondary)
        }
        .padding()
        .presentationDragIndicator(.visible)
    }
}

#Preview("Review Dashboard") {
    NavigationStack {
        ReviewDashboardView()
    }
}

#Preview("Review Quiz") {
    NavigationStack {
        QuizReviewView(quiz: .sample(.pending))
    }
}
