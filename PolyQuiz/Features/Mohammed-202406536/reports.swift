//
//  reports.swift
//  PolyQuiz
//

import SwiftUI

/// Admin list of reported quizzes and questions.
struct ReportsView: View {
    /// The two tabs of the screen.
    enum Part: Hashable, CaseIterable { case quizzes, questions }
    /// Open reports or closed ones.
    enum Filter: Hashable, CaseIterable { case open, resolved }

    @State private var part: Part = .quizzes
    @State private var filter: Filter = .open
    @State private var quizReports = ReportListModel(.quiz)
    @State private var questionReports = ReportListModel(.question)
    @State private var removing: ReportGroup?
    @State private var isSaving = false
    @State private var banner: GameBanner?

    private var model: ReportListModel { part == .quizzes ? quizReports : questionReports }
    private var shown: [ReportGroup] { filter == .open ? model.open : model.resolved }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                GameSegmented(options: Part.allCases, selection: $part) { item in
                    item == .quizzes ? "Quizzes (\(quizReports.open.count))"
                                     : "Questions (\(questionReports.open.count))"
                }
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

                Text("Reported players are in Accounts.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar("Reports")
        .gameBanner($banner)
        .onAppear { quizReports.start(); questionReports.start() }
        .onDisappear { quizReports.stop(); questionReports.stop() }
        .alert(part == .quizzes ? "Unpublish this quiz?" : "Remove this question?",
               isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
               presenting: removing) { group in
            if part == .quizzes {
                Button("Unpublish quiz", role: .destructive) { unpublish(group) }
            } else {
                Button("Remove question", role: .destructive) { remove(group) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text(part == .quizzes
                 ? "Players can't choose it any more. The creator is told why and can fix it."
                 : "Games will stop using it, and the quiz creator is told to fix it.")
        }
    }

    /// One reported quiz or question, with its buttons.
    private func card(_ group: ReportGroup) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "flag")
                .foregroundStyle(Theme.danger)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                Text(group.title).font(.subheadline.bold())
                Text("Reported \(group.timesText) · “\(group.mainReason)”")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if filter == .open {
                    HStack(spacing: 8) {
                        AdminPill(title: "Dismiss") { dismissReport(group) }
                        AdminPill(title: part == .quizzes ? "Unpublish quiz" : "Remove question", textColor: Theme.danger) { removing = group }
                    }
                    .disabled(isSaving)
                    .padding(.top, 4)
                } else {
                    CreatorBadge(text: group.resolution)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .pqCard()
    }

    private func dismissReport(_ group: ReportGroup) {
        save {
            try await ReportStore.resolve(group, resolution: "Dismissed")
            banner = GameBanner(title: "Report dismissed")
        }
    }

    private func unpublish(_ group: ReportGroup) {
        save {
            let found = try await ReportStore.unpublishQuiz(group)
            try await ReportStore.resolve(group, resolution: found ? "Quiz unpublished" : "Quiz was deleted")
            banner = found ? GameBanner(title: "Quiz unpublished", message: "The creator was told why.")
                           : GameBanner(title: "This quiz was already deleted")
        }
    }

    /// Takes the question out of its quiz and closes the reports.
    private func remove(_ group: ReportGroup) {
        save {
            guard try await ReportStore.removeQuestion(group.targetID) > 0 else {
                banner = GameBanner(title: "Question not found in an approved quiz",
                                    message: "It may be built into the app, or its quiz was unpublished.",
                                    style: .warning)
                return
            }
            try await ReportStore.resolve(group, resolution: "Question removed")
            banner = GameBanner(title: "Question removed", message: "Games will not use it any more.")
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

#Preview {
    NavigationStack {
        ReportsView()
    }
}
