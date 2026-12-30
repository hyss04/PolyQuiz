
import SwiftUI

// MARK: - My Quizzes

struct MyQuizzesView: View {
    /// The filter chips of My Quizzes.
    enum QuizFilter: String, CaseIterable {
        case all = "All", pending = "Pending", approved = "Approved", rejected = "Rejected"
    }

    /// The Log out button only shows when this is set.
    var onLogout: (() -> Void)? = nil

    @State private var selected: QuizFilter = .all
    @State private var model = CreatorQuizList()
    @State private var stats = QuizStatsModel()          // live plays and scores of my quizzes
    @State private var unreadCount = 0
    @Environment(SessionStore.self) private var session: SessionStore?     // nil in previews
    /// The open quiz. Kept apart from the list, so the page stays open when its status changes.
    @State private var opened: SubmittedQuiz?

    private var shown: [SubmittedQuiz] {
        guard let status = CreatorQuizStatus(rawValue: selected.rawValue) else { return model.quizzes }
        return model.quizzes(with: status)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    CreatorStatCard(number: "\(model.quizzes.count)", label: "Quizzes")
                    CreatorStatCard(number: "\(stats.total.plays)", label: "Plays")
                    CreatorStatCard(number: stats.total.averageText, label: "Avg score")
                }

                GameSegmented(options: QuizFilter.allCases, selection: $selected) { $0.rawValue }

                if let message = model.errorMessage {
                    Text(message).font(.subheadline).foregroundStyle(Theme.danger)
                } else if model.isLoading {
                    ProgressView().padding(.vertical, 32)
                } else if shown.isEmpty {
                    Text("No quizzes here yet")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 32)
                }

                ForEach(shown) { quiz in
                    Button { opened = quiz } label: { row(quiz) }
                        .buttonStyle(.plain)
                }

                NavigationLink("Create Quiz") { QuizCreator() }
                    .buttonStyle(.gamePrimary)
                    .padding(.top, 6)
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar("My Quizzes")
        .navigationDestination(item: $opened) { destination($0) }
        .toolbar {
            if session != nil {
                ToolbarItem(placement: .topBarTrailing) { bell }
            }
            if let onLogout {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Log out", action: onLogout)
                        .font(.subheadline.weight(.semibold))
                        .tint(.white)
                }
            }
        }
        .onAppear { model.start(.mine, viewer: "list") }
        .onDisappear { model.stop(viewer: "list") }
        .onChange(of: model.quizzes.map(\.id), initial: true) { _, ids in stats.watch(ids) }
        .task(id: session?.user?.id) { await watchNotifications() }
    }

    /// Opens the notifications.
    private var bell: some View {
        NavigationLink {
            NotificationsView()
        } label: {
            Image(systemName: unreadCount > 0 ? "bell.badge" : "bell")
        }
        .tint(.white)
        .accessibilityLabel("Notifications")
        .accessibilityValue(unreadCount > 0 ? "\(unreadCount) unread" : "")
    }

    /// Live number of unread notifications.
    private func watchNotifications() async {
        guard let uid = session?.user?.id else { return }
        do {
            for try await list in ProfileService().notificationsUpdates(for: uid) {
                unreadCount = list.filter { !$0.isRead }.count
            }
        } catch {
            unreadCount = 0
        }
    }

    @ViewBuilder
    private func destination(_ quiz: SubmittedQuiz) -> some View {
        if quiz.status == .pending {
            QuizCreator(editing: quiz.draft, isSent: true)       // read only while the admin reviews it
        } else {
            CreatorQuizView(model: model, stats: stats, original: quiz)
        }
    }

    /// One of the creator's quizzes, with its status and stats.
    private func row(_ quiz: SubmittedQuiz) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(quiz.title).font(.subheadline.bold())
                CreatorStatusBadge(status: quiz.status)
                Text(subtitle(quiz))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .pqCard()
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the quiz")
    }

    private func subtitle(_ quiz: SubmittedQuiz) -> String {
        switch quiz.status {
        case .pending:  "Waiting for admin review"
        case .approved: stats.plays(of: quiz.id).text
        case .rejected: "Reason: \(quiz.rejectionReason)"
        case .draft:    "Not published"
        }
    }
}

// MARK: - One quiz (rejected, published or unpublished)

struct CreatorQuizView: View {
    let model: CreatorQuizList
    var stats = QuizStatsModel()
    let original: SubmittedQuiz

    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session: SessionStore?     // nil in previews
    @State private var confirmDelete = false
    @State private var confirmUnpublish = false
    @State private var isSaving = false
    @State private var banner: GameBanner?

    /// The newest version, so the page changes by itself after Unpublish or Resubmit.
    private var quiz: SubmittedQuiz { model.quizzes.first { $0.id == original.id } ?? original }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                switch quiz.status {
                case .rejected: rejected
                case .approved: published
                case .pending:  pending
                case .draft:    unpublished
                }
            }
            .foregroundStyle(Theme.ink)
            .disabled(isSaving)
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar(quiz.title)
        .gameBanner($banner)
        .onAppear { model.start(.mine, viewer: "quiz") }
        .onDisappear { model.stop(viewer: "quiz") }
        .alert("Delete this quiz?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) {
                run {
                    try await CreatorQuizStore.delete(original.id)
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone.")
        }
        .alert("Unpublish this quiz?", isPresented: $confirmUnpublish) {
            Button("Unpublish") {
                run {
                    try await CreatorQuizStore.unpublish(original.id)
                    banner = GameBanner(title: "Quiz unpublished")
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("New games will not use it. To publish it again, submit it for review.")
        }
    }

    // MARK: Rejected

    @ViewBuilder
    private var rejected: some View {
        HStack(spacing: 12) {
            Image(systemName: "xmark").font(.headline)
            VStack(alignment: .leading, spacing: 2) {
                Text("Rejected by admin").font(.subheadline.bold())
                Text(rejectedText).font(.caption)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(12)
        .pqCard(fill: Theme.danger)
        .accessibilityElement(children: .combine)

        VStack(alignment: .leading, spacing: 4) {
            Text("Reason").font(.caption.bold())
            Text(quiz.rejectionReason.isEmpty ? "No reason was given." : quiz.rejectionReason)
                .font(.subheadline)
        }
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
        .padding(12)
        .pqCard(shadow: false)

        flaggedQuestions

        editLink("Edit & Resubmit")
        deleteButton
    }

    /// Flagged by the admin, or removed from games after a player's report.
    @ViewBuilder
    private var flaggedQuestions: some View {
        let flagged = Array(quiz.questions.enumerated()).filter { $0.element.isFlagged }
        if !flagged.isEmpty {
            Text("Flagged questions").font(.headline)
            ForEach(flagged, id: \.element.id) { index, question in
                VStack(alignment: .leading, spacing: 8) {
                    Text("Q\(index + 1) · \(question.text)").font(.caption.bold())
                    CreatorBadge(text: "Flagged", fill: Theme.warning, textColor: .black)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .pqCard(shadow: false)
            }
        }
    }

    private var rejectedText: String {
        guard let date = quiz.reviewedAt else { return "You can edit and resubmit" }
        return "Reviewed \(date.formatted(.relative(presentation: .named))) · you can edit and resubmit"
    }

    // MARK: Published

    @ViewBuilder
    private var published: some View {
        CreatorBadge(text: "Live", fill: Theme.success, textColor: .white)

        HStack(spacing: 12) {
            CreatorStatCard(number: "\(stats.plays(of: quiz.id).plays)", label: "Plays")
            CreatorStatCard(number: stats.plays(of: quiz.id).averageText, label: "Avg score")
            CreatorStatCard(number: "\(quiz.questions.count)", label: "Questions")
        }

        if session?.user?.userRole != .Admin {
            note("Editing a published quiz sends it back to admin review before changes go live.")
        }

        flaggedQuestions

        editLink("Edit quiz")
        Button("Unpublish") { confirmUnpublish = true }
            .buttonStyle(.gameSecondary)
        deleteButton
    }

    // MARK: Pending and unpublished

    @ViewBuilder
    private var pending: some View {
        CreatorStatusBadge(status: .pending)
        note("Sent to admin. You will see the decision here and in My Quizzes.")
    }

    @ViewBuilder
    private var unpublished: some View {
        CreatorStatusBadge(status: .draft)
        note("This quiz is not published. Submit it for review to publish it again.")
        editLink("Edit & Submit")
        deleteButton
    }

    // MARK: Helpers

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .pqCard(fill: Theme.highlight, shadow: false)
    }

    private func editLink(_ title: String) -> some View {
        NavigationLink(title) { QuizCreator(editing: quiz.draft) }
            .buttonStyle(.gamePrimary)
            .padding(.top, 6)
    }

    private var deleteButton: some View {
        Button { confirmDelete = true } label: {
            Text("Delete quiz").foregroundStyle(Theme.danger)
        }
        .buttonStyle(.gameSecondary)
    }

    /// Runs the work and shows a banner if it fails.
    private func run(_ work: @escaping () async throws -> Void) {
        isSaving = true
        Task {
            do {
                try await work()
            } catch {
                banner = GameBanner(title: "Something went wrong", message: error.localizedDescription, style: .error)
            }
            isSaving = false
        }
    }
}

/// One number with its label.
struct CreatorStatCard: View {
    let number: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Text(number)
                .font(.title2.bold())
                .foregroundStyle(Theme.ink)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .pqCard(shadow: false)
        .accessibilityElement(children: .combine)
    }
}

#Preview("My Quizzes") {
    NavigationStack {
        MyQuizzesView(onLogout: {})
    }
}

#Preview("Rejected quiz") {
    NavigationStack {
        CreatorQuizView(model: CreatorQuizList(), original: .sample(.rejected))
    }
}

#Preview("Published quiz") {
    NavigationStack {
        CreatorQuizView(model: CreatorQuizList(), original: .sample(.approved))
    }
}
