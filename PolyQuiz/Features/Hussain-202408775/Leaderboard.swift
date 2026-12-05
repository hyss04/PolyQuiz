//
//  Leaderboard.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import SwiftUI
import Observation

struct LeaderboardEntry: Identifiable, Hashable {
    let id: String
    let rank: Int
    let username: String
    let points: Int
    let category: String
    let isCurrentUser: Bool

    static let sampleEntries: [LeaderboardEntry] = [
        LeaderboardEntry(
            id: "1",
            rank: 1,
            username: "noor_q",
            points: 9000,
            category: "General Knowledge",
            isCurrentUser: false
        ),
        LeaderboardEntry(
            id: "2",
            rank: 2,
            username: "tariq_bh",
            points: 8400,
            category: "Reasoning",
            isCurrentUser: false
        ),
        LeaderboardEntry(
            id: "3",
            rank: 3,
            username: "hussain_bh",
            points: 3200,
            category: "Bahrain",
            isCurrentUser: true
        )
    ]
}

@Observable
final class LeaderboardViewModel {
    var entries: [LeaderboardEntry] = LeaderboardEntry.sampleEntries
    var statusNote: String = "Sprint 1 • Initial data structure ready"
}

struct LeaderboardView: View {
    @State private var viewModel = LeaderboardViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.md) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Rankings & Leaderboards")
                            .font(.title2.bold())
                            .foregroundStyle(Theme.ink)

                        Text(viewModel.statusNote)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pqCard()

                    VStack(spacing: Theme.Spacing.sm) {
                        ForEach(viewModel.entries) { entry in
                            HStack(spacing: Theme.Spacing.sm) {
                                Text("#\(entry.rank)")
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(Theme.navy)
                                    .frame(width: 36, alignment: .leading)

                                AvatarView(name: entry.username, size: 40)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.username)
                                        .font(.headline)
                                        .foregroundStyle(Theme.ink)

                                    Text(entry.category)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Text("\(entry.points) pts")
                                    .font(.subheadline.bold().monospacedDigit())
                                    .foregroundStyle(Theme.ink)
                            }
                            .padding(Theme.Spacing.sm)
                            .pqCard(
                                fill: entry.isCurrentUser ? Theme.highlight : Theme.surface,
                                shadow: false
                            )
                        }
                    }
                }
                .padding(Theme.Spacing.md)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.background)
            .navigationTitle("Leaderboard")
        }
    }
}

#Preview {
    LeaderboardView()
}
