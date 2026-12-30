//
//  BadgesView.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 29/11/2026.
//

import SwiftUI

/// Wires `BadgesView` to the session store, the pin sheet, the detail
/// screen and the "Badge unlocked!" modal.
struct BadgesScreen: View {
    @Environment(AppSessionStore.self) private var session
    @State private var pinTarget: Badge?
    @State private var detailBadge: Badge?
    @State private var showUnlocked = false

    var body: some View {
        BadgesView(
            badges: session.badges,
            newBadge: session.newBadge,
            level: session.currentUser?.level ?? 1,
            pinnedIDs: Set(session.pinnedBadgeIDs),
            onViewNew: { _ in showUnlocked = true },
            onSelect: { badge in
                // Unlocked badges can be pinned; locked ones show their progress.
                if badge.isUnlocked {
                    pinTarget = badge
                } else {
                    detailBadge = badge
                }
            }
        )
        .pqNavigationBar("Badges")
        .toolbar(.hidden, for: .tabBar)
        .navigationDestination(item: $detailBadge) { badge in
            BadgeDetailView(badge: badge)
        }
        .sheet(item: $pinTarget) { badge in
            PinBadgeSheet(
                badge: badge,
                pinState: BadgeRules.pinState(for: badge, pinnedIDs: session.pinnedBadgeIDs),
                onConfirm: {
                    session.togglePin(badge)
                    pinTarget = nil
                },
                onCancel: { pinTarget = nil }
            )
            .presentationDetents([.height(340)])
            .presentationBackground(Theme.sheet)
            .presentationDragIndicator(.visible)
        }
        .overlay {
            if showUnlocked, let badge = session.newBadge {
                BadgeUnlockedModal(badge: badge) {
                    showUnlocked = false
                    session.dismissNewBadge()
                }
            }
        }
    }
}

/// All badges in a grid.
struct BadgesView: View {
    let badges: [Badge]
    let newBadge: Badge?
    let level: Int
    var pinnedIDs: Set<String> = []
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
                        BadgeTile(badge: badge, isPinned: pinnedIDs.contains(badge.id)) {
                            onSelect(badge)
                        }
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

    /// Tells the player about a new badge.
    private func newBadgeBanner(_ badge: Badge) -> some View {
        HStack {
            Text("New badge: \(badge.title)!")
                .font(.subheadline.bold())
            Spacer()
            Button("View") { onViewNew(badge) }
                .font(.subheadline.bold())
                .foregroundStyle(Theme.onSelected)
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.vertical, Theme.Spacing.xs + 2)
                .background(Theme.selected)
                .clipShape(Capsule())
        }
        .padding(Theme.Spacing.md)
        .pqCard(shadow: false)
    }

    /// How many badges are unlocked.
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

/// One badge in the grid.
struct BadgeTile: View {
    let badge: Badge
    var isPinned: Bool = false
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            VStack(spacing: Theme.Spacing.xs + 2) {
                BadgeIcon(badge: badge, size: 52)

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
            .overlay(alignment: .topTrailing) {
                if isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(Color.navyLink)
                        .padding(6)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
    }

    private var accessibilityText: String {
        var text = "\(badge.title), \(badge.isUnlocked ? "unlocked" : "locked")"
        if isPinned { text += ", pinned to profile" }
        return text
    }
}

#Preview("Badges view") {
    BadgesView(
        badges: Badge.samples,
        newBadge: Badge.samples.first,
        level: 5,
        pinnedIDs: ["10wins"]
    )
}

#Preview("Badges screen") {
    NavigationStack {
        BadgesScreen()
    }
    .environment(AppSessionStore())
}
