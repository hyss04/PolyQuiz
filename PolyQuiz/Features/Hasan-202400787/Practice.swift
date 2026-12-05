//
//  Practice.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import SwiftUI

enum PracticeCategory: String, CaseIterable, Identifiable {
    case reasoning = "Reasoning"
    case memory = "Memory"
    case language = "Language"
    case generalKnowledge = "General Knowledge"
    case bahrain = "Bahrain"
    case science = "Science"

    var id: String { rawValue }

    // Placeholder SF Symbols
    var icon: String {
        switch self {
        case .reasoning: "brain.head.profile"
        case .memory: "clock"
        case .language: "globe"
        case .generalKnowledge: "book"
        case .bahrain: "mappin.and.ellipse"
        case .science: "atom"
        }
    }
}

enum PracticeDifficulty: String, CaseIterable, Identifiable {
    case easy = "Easy"
    case medium = "Medium"
    case hard = "Hard"

    var id: String { rawValue }
}

struct PracticeView: View {
    var onStart: (PracticeCategory, PracticeDifficulty) -> Void = { _, _ in }

    @State private var search = ""
    @State private var selected: PracticeCategory? = .reasoning
    @State private var difficulty: PracticeDifficulty = .medium

    private let columns = [
        GridItem(.flexible(), spacing: Theme.Spacing.md),
        GridItem(.flexible())
    ]

    private var filtered: [PracticeCategory] {
        search.isEmpty
            ? PracticeCategory.allCases
            : PracticeCategory.allCases.filter {
                $0.rawValue.localizedCaseInsensitiveContains(search)
            }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                searchBar

                Text("Choose a category")
                    .font(.title3.bold())

                LazyVGrid(columns: columns, spacing: Theme.Spacing.md) {
                    ForEach(filtered) { category in
                        categoryTile(category)
                    }
                }

                Text("Difficulty")
                    .font(.title3.bold())
                    .padding(.top, Theme.Spacing.sm)

                difficultyPicker

                Button("Start Practice") {
                    if let selected { onStart(selected, difficulty) }
                }
                .buttonStyle(PQPrimaryButtonStyle())
                .disabled(selected == nil)
                .opacity(selected == nil ? 0.5 : 1)
                .padding(.top, Theme.Spacing.sm)

                Text("Your next level adjusts to your performance")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.background)
    }

    private var searchBar: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search categories", text: $search)
        }
        .padding(Theme.Spacing.md)
        .pqCard(shadow: false)
    }

    private func categoryTile(_ category: PracticeCategory) -> some View {
        Button {
            selected = category
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                Image(systemName: category.icon)
                    .font(.title2)
                Text(category.rawValue)
                    .font(.subheadline.bold())
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .padding(Theme.Spacing.md)
            .pqCard(
                fill: selected == category ? Theme.highlight : Theme.surface,
                shadow: selected == category
            )
        }
        .buttonStyle(.plain)
    }

    private var difficultyPicker: some View {
        HStack(spacing: 0) {
            ForEach(PracticeDifficulty.allCases) { level in
                Button {
                    difficulty = level
                } label: {
                    Text(level.rawValue)
                        .font(.subheadline.bold())
                        .foregroundStyle(difficulty == level ? .white : Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.sm)
                        .background(difficulty == level ? Color.black : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radius - 2, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .pqCard(fill: Theme.muted.opacity(0.4), shadow: false)
    }
}

#Preview {
    PracticeView()
}
