//
//  CreatedQuizzesView.swift
//  PolyQuiz
//
//  Practice -> Choose a quiz: the approved quizzes made by Quiz Creators (by hand or with the
//  AI Generator) and the ready-made ones. Tap one to play it, or the flag to report it.
//

import SwiftUI

/// List of quizzes to choose from in Practice.
struct CreatedQuizzesView: View {
    var onPlay: (PlayableQuiz, Bool) -> Void = { _, _ in }

    @State private var quizzes = QuestionBank.quizzes
    @State private var isLoading = QuestionBank.quizzes.isEmpty
    @State private var search = ""
    @State private var timed = false
    @Environment(SessionStore.self) private var account: SessionStore?     // nil in previews

    private var shown: [PlayableQuiz] { quizzes.filter { $0.matches(search) } }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.md) {
                if !quizzes.isEmpty {
                    searchBar
                    Toggle("Timed mode (speed bonus)", isOn: $timed)
                        .font(.subheadline.bold())
                        .tint(Theme.action)
                        .padding(Theme.Spacing.md)
                        .pqCard(shadow: false)
                }

                if isLoading {
                    ProgressView("Loading quizzes…")
                        .padding(.vertical, 40)
                } else if quizzes.isEmpty {
                    EmptyStateView(
                        icon: "sparkles",
                        title: "No quizzes yet",
                        message: "Quizzes made by Quiz Creators appear here after an admin approves them. Pull down to refresh."
                    )
                    .padding(.vertical, 40)
                } else if shown.isEmpty {
                    EmptyStateView(icon: "magnifyingglass", title: "No quizzes found", message: "Try a different search.")
                        .padding(.vertical, 40)
                }

                ForEach(shown) { quiz in
                    HStack(spacing: Theme.Spacing.xs) {
                        Button { onPlay(quiz, timed) } label: {
                            HStack(spacing: Theme.Spacing.sm) {
                                QuizLabel(quiz: quiz)
                                Image(systemName: "play.fill").foregroundStyle(Theme.ink)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Starts the quiz")

                        if !quiz.isReadyMade && quiz.creatorID != account?.user?.id {
                            ReportQuizButton(quizID: quiz.id, title: quiz.title, isCompact: true)
                        }
                    }
                    .padding(Theme.Spacing.md)
                    .pqCard()
                }
            }
            .padding(Theme.Spacing.md)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background)
        .pqNavigationBar("Choose a Quiz")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        await QuestionBank.refresh()
        quizzes = QuestionBank.quizzes
        isLoading = false
    }

    /// Search by name.
    private var searchBar: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search quizzes", text: $search)
        }
        .padding(Theme.Spacing.md)
        .pqCard(shadow: false)
    }
}
