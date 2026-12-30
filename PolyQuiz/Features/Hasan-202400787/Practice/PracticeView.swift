//
//  PracticeView.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 29/11/2026.
//

import SwiftUI

/// First screen of Practice: category, difficulty and timer.
struct PracticeView: View {
    /// Difficulty to preselect when a category is chosen (the level saved for it).
    let initialDifficulty: (QuizCategory) -> QuestionDifficulty
    let onStart: (QuizCategory, QuestionDifficulty, Bool) -> Void
    let onOpenQuizzes: () -> Void

    /// Category chosen on Home or Profile; applied when `requestID` changes.
    let requestedCategory: QuizCategory?
    let requestID: UUID?

    @State private var search = ""
    @State private var selected: QuizCategory = .generalKnowledge
    @State private var difficulty: QuestionDifficulty = .medium
    @State private var timed = false

    // Explicit init: a memberwise init is private because of the private
    // @State properties, so other files (RootView) couldn't create this view.
    init(
        requestedCategory: QuizCategory? = nil,
        requestID: UUID? = nil,
        initialDifficulty: @escaping (QuizCategory) -> QuestionDifficulty = { _ in .medium },
        onStart: @escaping (QuizCategory, QuestionDifficulty, Bool) -> Void = { _, _, _ in },
        onOpenQuizzes: @escaping () -> Void = {}
    ) {
        self.requestedCategory = requestedCategory
        self.requestID = requestID
        self.initialDifficulty = initialDifficulty
        self.onStart = onStart
        self.onOpenQuizzes = onOpenQuizzes
    }

    /// One row per category on iPhone, side by side on iPad.
    private let columns = [GridItem(.adaptive(minimum: 230), spacing: Theme.Spacing.md)]

    /// The categories that fit the search.
    private var filtered: [QuizCategory] {
        let query = search.trimmed
        return query.isEmpty
            ? QuizCategory.allCases
            : QuizCategory.allCases.filter {
                $0.rawValue.localizedCaseInsensitiveContains(query)
            }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                searchBar

                createdQuizzesCard

                Text("Choose a category")
                    .font(.title3.bold())

                if filtered.isEmpty {
                    EmptyStateView(
                        icon: "magnifyingglass",
                        title: "No categories found",
                        message: "Try a different search."
                    )
                } else {
                    LazyVGrid(columns: columns, spacing: Theme.Spacing.md) {
                        ForEach(filtered) { category in
                            categoryTile(category)
                        }
                    }
                }

                Text("Difficulty")
                    .font(.title3.bold())
                    .padding(.top, Theme.Spacing.sm)

                difficultyPicker

                Text("10 questions: \(QuestionMix(difficulty, count: 10).text)")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                timedCard

                Button("Start Practice") {
                    onStart(selected, difficulty, timed)
                }
                .buttonStyle(PQPrimaryButtonStyle())
                .disabled(!filtered.contains(selected))
                .opacity(filtered.contains(selected) ? 1 : 0.5)
                .padding(.top, Theme.Spacing.sm)
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.background)
        .onChange(of: requestID, initial: true) {
            if let requestedCategory { selected = requestedCategory }
        }
        .onAppear { difficulty = initialDifficulty(selected) }
        .onChange(of: selected) { _, newValue in
            difficulty = initialDifficulty(newValue)
        }
    }

    /// Opens the list of quizzes.
    private var createdQuizzesCard: some View {
        Button(action: onOpenQuizzes) {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: "sparkles")
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Choose a quiz")
                        .font(.subheadline.bold())
                    Text("Pick one by name: by Quiz Creators, AI or ready-made")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
            }
            .foregroundStyle(Theme.ink)
            .padding(Theme.Spacing.md)
            .pqCard(fill: Theme.highlight)
        }
        .buttonStyle(.plain)
    }

    /// Turns the timer on or off.
    private var timedCard: some View {
        Toggle(isOn: $timed) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Timed mode (speed bonus)")
                    .font(.subheadline.bold())
                Text("Level saved per category · 80%+ levels up")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .tint(Theme.action)
        .padding(Theme.Spacing.md)
        .pqCard(shadow: false)
    }

    /// Search for a category.
    private var searchBar: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search categories", text: $search)
        }
        .padding(Theme.Spacing.md)
        .pqCard(shadow: false)
    }

    /// One category; blue when chosen.
    private func categoryTile(_ category: QuizCategory) -> some View {
        let isSelected = selected == category

        return Button {
            selected = category
        } label: {
            HStack(spacing: Theme.Spacing.md) {
                Image(systemName: category.icon)
                    .font(.title2)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(category.rawValue)
                        .font(.subheadline.bold())
                    Text("\(SharedQuestionBank.questions(in: category).count) questions")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.md)
            .pqCard(
                fill: isSelected ? Theme.highlight : Theme.surface,
                shadow: isSelected
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Easy, Medium or Hard.
    private var difficultyPicker: some View {
        HStack(spacing: 0) {
            ForEach(QuestionDifficulty.allCases) { level in
                let isSelected = difficulty == level

                Button {
                    difficulty = level
                } label: {
                    Text(level.rawValue)
                        .font(.subheadline.bold())
                        .foregroundStyle(isSelected ? Theme.onSelected : Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.sm)
                        .background(isSelected ? Theme.selected : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radius - 2, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .pqCard(fill: Theme.muted.opacity(0.4), shadow: false)
    }
}

#Preview {
    PracticeView()
}
