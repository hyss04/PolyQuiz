//
//  BadgesView.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 29/11/2026.
//

import SwiftUI

/// Wires `BadgesView` to the session store and navigation.
struct BadgesScreen: View {
    @Environment(AppSessionStore.self) private var session
    @State private var selectedBadge: Badge?

    var body: some View {
        BadgesView(
            badges: session.badges,
            newBadge: session.newBadge,
            level: session.currentUser?.level ?? 1,
            onViewNew: { selectedBadge = $0 },
            onSelect: { selectedBadge = $0 }
        )
        .pqNavigationBar("Badges")
        .navigationDestination(item: $selectedBadge) { badge in
            // TODO: replace with the Badge detail screen (and the pin sheet).
            EmptyStateView(
                icon: badge.isUnlocked ? badge.icon : "lock",
                title: badge.title,
                message: badge.summary
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .pqNavigationBar("Badge")
        }
    }
}

struct BadgesView: View {
    let badges: [Badge]
    let newBadge: Badge?
    let level: Int
    var onViewNew: (Badge) -> Void = { _ in }
    var onSelect: (Badge) -> Void = { _ in }

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: Theme.Spacing.md),
            count: 3
        )
    }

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
                .background(Theme.ink)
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
                PQChip(text: "Level \(level)")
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

                    Image(systemName: badge.isUnlocked ? badge.icon : "lock")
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(badge.title), \(badge.isUnlocked ? "unlocked" : "locked")"))
    }
}

#Preview("Badges view") {
    BadgesView(badges: Badge.samples, newBadge: Badge.samples.first, level: 5)
}

#Preview("Badges screen") {
    NavigationStack {
        BadgesScreen()
    }
    .environment(AppSessionStore())
}
