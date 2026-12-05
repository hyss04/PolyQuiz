//
//  Badges.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import SwiftUI

struct Badge: Identifiable, Hashable {
    let id: String
    let title: String
    let isUnlocked: Bool

    // Placeholder sample data
    static let samples: [Badge] = [
        .init(id: "10wins", title: "10 Wins", isUnlocked: true),
        .init(id: "7streak", title: "7-Day Streak", isUnlocked: true),
        .init(id: "firstwin", title: "First Win", isUnlocked: true),
        .init(id: "top10", title: "Top 10", isUnlocked: true),
        .init(id: "perfect", title: "Perfect Score", isUnlocked: true),
        .init(id: "dailyx7", title: "Daily x7", isUnlocked: true),
        .init(id: "tournament", title: "Tournament", isUnlocked: true),
        .init(id: "100games", title: "100 Games", isUnlocked: false),
        .init(id: "dailyx30", title: "Daily x30", isUnlocked: false),
        .init(id: "creator", title: "Creator", isUnlocked: false),
        .init(id: "nightowl", title: "Night Owl", isUnlocked: false),
        .init(id: "speedster", title: "Speedster", isUnlocked: false)
    ]
}

struct BadgesView: View {
    var badges: [Badge] = Badge.samples
    var newBadge: Badge? = Badge.samples.first
    var level: Int = 5
    var onViewNew: (Badge) -> Void = { _ in }
    var onSelect: (Badge) -> Void = { _ in }

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: Theme.Spacing.md),
        count: 3
    )

    private var unlockedCount: Int { badges.filter(\.isUnlocked).count }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.md) {
                if let newBadge {
                    newBadgeBanner(newBadge)
                }

                progressCard

                LazyVGrid(columns: columns, spacing: Theme.Spacing.md) {
                    ForEach(badges) { badge in
                        BadgeTile(badge: badge) { onSelect(badge) }
                    }
                }
                .padding(.top, Theme.Spacing.xs)

                Text("Tap a badge to pin it to your profile")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, Theme.Spacing.sm)
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.background)
    }

    private func newBadgeBanner(_ badge: Badge) -> some View {
        HStack {
            Text("New badge: \(badge.title)!")
                .font(.subheadline.bold())
            Spacer()
            Button("View") { onViewNew(badge) }
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.vertical, Theme.Spacing.xs + 2)
                .background(Color.black)
                .clipShape(Capsule())
        }
        .padding(Theme.Spacing.md)
        .pqCard(shadow: false)
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Text("Progress: \(unlockedCount) / \(badges.count) badges")
                    .font(.subheadline.bold())
                Spacer()
                Text("Level \(level)")
                    .font(.caption.bold())
                    .padding(.horizontal, Theme.Spacing.sm)
                    .padding(.vertical, 3)
                    .background(Theme.cyan)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Theme.ink, lineWidth: Theme.border))
            }
            ProgressBar(value: Double(unlockedCount) / Double(max(badges.count, 1)))
        }
        .padding(Theme.Spacing.md)
        .pqCard(shadow: false)
    }
}

struct BadgeTile: View {
    let badge: Badge
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            VStack(spacing: Theme.Spacing.xs + 2) {
                ZStack {
                    Circle()
                        .fill(badge.isUnlocked ? Theme.cyan : Theme.muted.opacity(0.6))
                    Circle()
                        .stroke(Theme.ink, lineWidth: Theme.border)

                    // Placeholder icons
                    Image(systemName: badge.isUnlocked ? "star" : "lock")
                        .font(.title3)
                        .foregroundStyle(badge.isUnlocked ? Theme.ink : .secondary)
                }
                .frame(width: 52, height: 52)

                Text(badge.title)
                    .font(.caption.bold())
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .foregroundStyle(badge.isUnlocked ? Theme.ink : .secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 96)
            .padding(.vertical, Theme.Spacing.sm)
            .pqCard(
                fill: badge.isUnlocked ? Theme.surface : Theme.muted.opacity(0.3),
                shadow: badge.isUnlocked
            )
        }
        .buttonStyle(.plain)
    }
}

struct ProgressBar: View {
    var value: Double
    var fill: Color = Theme.navy

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.muted.opacity(0.5))
                Capsule()
                    .fill(fill)
                    .frame(width: geo.size.width * min(max(value, 0), 1))
            }
            .overlay(Capsule().stroke(Theme.ink, lineWidth: Theme.border))
        }
        .frame(height: 10)
    }
}

#Preview {
    BadgesView()
}
