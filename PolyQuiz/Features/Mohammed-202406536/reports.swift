//
//  reports.swift
//  PolyQuiz
//
//  Everything players reported: players, quizzes and questions. Tapping a report opens the account,
//  the quiz or the question, where the admin can edit or remove it. That also closes the report.
//

import SwiftUI

/// Admin list of the reports.
struct ReportsView: View {
    /// The three tabs of the screen.
    enum Part: Hashable, CaseIterable { case players, quizzes, questions }
    /// Open reports or closed ones.
    enum Filter: Hashable, CaseIterable { case open, resolved }

    /// A reported quiz, opened in the review page.
    private struct OpenedQuiz: Hashable {
        let group: ReportGroup
        let quiz: SubmittedQuiz
    }

    @State private var part: Part = .players
    @State private var filter: Filter = .open
    @State private var playerReports = ReportListModel(.user)
    @State private var quizReports = ReportListModel(.quiz)
    @State private var questionReports = ReportListModel(.question)
    @State private var accounts = AdminAccountsModel()
    @State private var removing: ReportGroup?         // asks first
    @State private var openedPlayer: ReportGroup?
    @State private var openedQuiz: OpenedQuiz?
    @State private var openedQuestion: ReportedQuestion?
    @State private var isSaving = false
    @State private var banner: GameBanner?
    @Environment(SessionStore.self) private var session: SessionStore?     // nil in previews

    private var model: ReportListModel { list(part) }
    private var shown: [ReportGroup] { filter == .open ? model.open : model.resolved }

    private func list(_ part: Part) -> ReportListModel {
        switch part {
        case .players:   playerReports
        case .quizzes:   quizReports
        case .questions: questionReports
        }
    }

    private func name(_ part: Part) -> String {
        switch part {
        case .players:   "Players"
        case .quizzes:   "Quizzes"
        case .questions: "Questions"
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                GameSegmented(options: Part.allCases, selection: $part) { "\(name($0)) (\(list($0).open.count))" }
                GameSegmented(options: Filter.allCases, selection: $filter) { option in
                    option == .open ? "Open (\(model.open.count))" : "Resolved"
                }

                if let message = model.errorMessage {
                    Text(message).font(.subheadline).foregroundStyle(Theme.danger)
                } else if model.isLoading {
                    ProgressView().padding(.vertical, 40)
                } else if shown.isEmpty {
                    Text(filter == .open ? "No open reports" : "No resolved reports")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 40)
                }

                ForEach(shown) { card($0) }
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .disabled(isSaving)
        .overlay { if isSaving { ProgressView().controlSize(.large) } }
        .gameNavBar("Reports")
        .gameBanner($banner)
        .onAppear {
            Part.allCases.forEach { list($0).start() }
            accounts.start(viewer: "reports")
        }
        .onDisappear {
            Part.allCases.forEach { list($0).stop() }
            accounts.stop(viewer: "reports")
        }
        .navigationDestination(item: $openedPlayer) { group in
            AdminAccountDetailView(model: accounts, userID: group.targetID) { close(group, $0) }
        }
        .navigationDestination(item: $openedQuiz) { opened in
            QuizReviewView(quiz: opened.quiz) { close(opened.group, $0) }
        }
        .navigationDestination(item: $openedQuestion) { ReportedQuestionView(reported: $0) }
        .alert(removeTitle,
               isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
               presenting: removing) { group in
            Button(removeButton, role: .destructive) { remove(group) }
            Button("Cancel", role: .cancel) {}
        } message: { group in
            switch part {
            case .players:   Text("\(group.title) can't use PolyQuiz until an admin unbans the account.")
            case .quizzes:   Text("Players can't choose it any more. The creator is told why and can fix it.")
            case .questions: Text("Games will stop using it. If it is from a created quiz, the creator is told to fix it.")
            }
        }
    }

    // MARK: One report

    /// The account of a reported player. nil for the other tabs and for deleted accounts.
    private func player(_ group: ReportGroup) -> User? {
        part == .players ? accounts.users.first { $0.id == group.targetID } : nil
    }

    /// One reported player, quiz or question, with its buttons.
    private func card(_ group: ReportGroup) -> some View {
        let user = player(group)

        return VStack(alignment: .leading, spacing: 10) {
            Button { open(group) } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "flag")
                        .foregroundStyle(Theme.danger)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(user?.name ?? group.title).font(.subheadline.bold())
                        Text("Reported \(group.timesText) · \(group.reasonsText)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right").font(.caption.bold()).accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(openTitle)

            if filter == .open {
                GameFlowLayout(spacing: 8) {
                    AdminPill(title: openTitle, fill: Theme.action, textColor: .white) { open(group) }
                    if part != .players || canBan(group) {
                        AdminPill(title: removeButton, textColor: Theme.danger) { removing = group }
                    }
                    AdminPill(title: "Dismiss") { dismissReport(group) }
                }
            } else {
                HStack(spacing: 8) {
                    CreatorBadge(text: group.resolution)
                    if part == .questions, let id = removedID(group) {
                        AdminPill(title: "Put back") { putBack(id, group) }
                    }
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .pqCard()
    }

    private var openTitle: String {
        switch part {
        case .players:   "Open profile"
        case .quizzes:   "Open quiz"
        case .questions: "Open question"
        }
    }

    private var removeButton: String {
        switch part {
        case .players:   "Ban"
        case .quizzes:   "Unpublish"
        case .questions: "Remove"
        }
    }

    private var removeTitle: String {
        switch part {
        case .players:   "Ban this player?"
        case .quizzes:   "Unpublish this quiz?"
        case .questions: "Remove this question?"
        }
    }

    /// Not for deleted accounts, already banned ones, or the admin's own account.
    private func canBan(_ group: ReportGroup) -> Bool {
        player(group) != nil && accounts.banned[group.targetID] == nil && group.targetID != session?.user?.id
    }

    // MARK: Actions

    /// Opens the reported player, quiz or question.
    private func open(_ group: ReportGroup) {
        switch part {
        case .players:
            guard player(group) != nil else {
                banner = GameBanner(title: "This account was deleted", message: "You can dismiss the report.",
                                    style: .warning)
                return
            }
            openedPlayer = group
        case .quizzes:
            save {
                if let quiz = try await CreatorQuizStore.load(group.targetID) {
                    openedQuiz = OpenedQuiz(group: group, quiz: quiz)
                } else {
                    banner = GameBanner(title: "This quiz was deleted", message: "You can dismiss the report.",
                                        style: .warning)
                }
            }
        case .questions:
            save {
                openedQuestion = try await ReportStore.findQuestion(group)
                if openedQuestion == nil { showNotUsed() }
            }
        }
    }

    private func showNotUsed() {
        banner = GameBanner(title: "Games don't use this question any more",
                            message: "It was changed, or its quiz is not live. You can dismiss the report.",
                            style: .warning)
    }

    private func dismissReport(_ group: ReportGroup) {
        save {
            try await ReportStore.resolve(group, resolution: "Dismissed")
            banner = GameBanner(title: "Report dismissed")
        }
    }

    /// Set when the reported question is one of the app's own and is removed now.
    private func removedID(_ group: ReportGroup) -> String? {
        QuestionEdits.removedID { ReportStore.key(for: $0) == group.targetID }
    }

    private func putBack(_ id: String, _ group: ReportGroup) {
        save {
            try await QuestionEdits.putBack(id)
            try await ReportStore.resolve(group, resolution: "Question put back")
            banner = GameBanner(title: "Question put back", message: "Games can use it again.")
        }
    }

    /// Closes the report after the admin changed something on the opened page.
    private func close(_ group: ReportGroup, _ resolution: String) {
        save { try await ReportStore.resolve(group, resolution: resolution) }
    }

    /// Ban, Unpublish or Remove, straight from the card.
    private func remove(_ group: ReportGroup) {
        switch part {
        case .players:
            guard let user = player(group) else { return }
            save {
                let isBanned = await accounts.ban(user)
                banner = accounts.banner
                if isBanned { try await ReportStore.resolve(group, resolution: "Banned") }
            }
        case .quizzes:
            save {
                let found = try await ReportStore.unpublishQuiz(group)
                try await ReportStore.resolve(group, resolution: found ? "Quiz unpublished" : "Quiz was deleted")
                banner = found ? GameBanner(title: "Quiz unpublished", message: "The creator was told why.")
                               : GameBanner(title: "This quiz was already deleted")
            }
        case .questions:
            save {
                guard try await ReportStore.removeQuestion(group.targetID) > 0 else { return showNotUsed() }
                try await ReportStore.resolve(group, resolution: "Question removed")
                banner = GameBanner(title: "Question removed", message: "Games will not use it any more.")
            }
        }
    }

    /// Runs the work and shows a banner if it fails.
    private func save(_ work: @escaping () async throws -> Void) {
        isSaving = true
        Task {
            do {
                try await work()
            } catch {
                banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            }
            isSaving = false
        }
    }
}

// MARK: - One reported question

/// Shows a reported question and lets the admin edit or remove it.
struct ReportedQuestionView: View {
    let reported: ReportedQuestion

    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var confirmRemove = false
    @State private var isSaving = false
    @State private var isDone = false
    @State private var banner: GameBanner?

    private var question: CreatorQuestion { reported.question }

    /// "Football Fever, by Ali" or "One of the app's own questions".
    private var source: String {
        let quizzes = reported.quizzes.map { "\($0.title), by \($0.creatorName)" }
        return (quizzes + (reported.builtInID == nil ? [] : ["PolyQuiz's own questions"])).joined(separator: "\n")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                questionCard

                VStack(alignment: .leading, spacing: 6) {
                    Text("Used in").font(.caption).foregroundStyle(.secondary)
                    Text(source).font(.subheadline)
                    Text("Reported \(reported.group.timesText)").font(.caption).foregroundStyle(.secondary)
                        .padding(.top, 6)
                    Text(reported.group.reasonsText).font(.subheadline)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .pqCard(shadow: false)

                VStack(spacing: 12) {
                    Button(isSaving ? "Saving..." : "Edit question") { isEditing = true }
                        .buttonStyle(.gamePrimary)
                    Button("Remove question") { confirmRemove = true }
                        .buttonStyle(.gameDestructive)
                    Button("Dismiss report") {
                        save("Dismissed", GameBanner(title: "Report dismissed")) {}
                    }
                    .buttonStyle(.gameSecondary)
                }
                .disabled(isSaving || isDone)
            }
            .foregroundStyle(Theme.ink)
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar("Reported Question")
        .gameBanner($banner)
        .sheet(isPresented: $isEditing) {
            AddQuestionView(editing: question, allowsPicture: reported.builtInID == nil) { edited in
                save("Question edited", GameBanner(title: "Question saved", message: "New games use your version.")) {
                    try await ReportStore.editQuestion(reported, to: edited)
                }
            }
            .presentationDetents([.large])
            .presentationBackground(Theme.sheet)
        }
        .alert("Remove this question?", isPresented: $confirmRemove) {
            Button("Remove", role: .destructive) {
                save("Question removed", GameBanner(title: "Question removed", message: "Games will not use it any more.")) {
                    _ = try await ReportStore.removeQuestion(reported.group.targetID)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(reported.quizzes.isEmpty ? "Games will stop using it."
                                          : "Games will stop using it, and the quiz creator is told to fix it.")
        }
    }

    /// The question, its options with the correct one marked, and the explanation.
    private var questionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question.text).font(.headline)
            if let data = question.imageData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 180)
                    .accessibilityLabel("Question image")
            }
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                let isCorrect = index == question.correctIndex
                Label(option, systemImage: isCorrect ? "checkmark.circle.fill" : "circle")
                    .font(isCorrect ? .subheadline.bold() : .subheadline)
                    .foregroundStyle(isCorrect ? Theme.success : Theme.ink)
                    .accessibilityLabel(isCorrect ? "\(option), correct answer" : option)
            }
            if let explanation = question.explanation, !explanation.isEmpty {
                Text(explanation).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pqCard()
    }

    /// Does the work, closes the report and goes back.
    private func save(_ resolution: String, _ success: GameBanner, _ work: @escaping () async throws -> Void) {
        isSaving = true
        Task {
            do {
                try await work()
                try await ReportStore.resolve(reported.group, resolution: resolution)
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
}

#Preview {
    NavigationStack {
        ReportsView()
    }
}
