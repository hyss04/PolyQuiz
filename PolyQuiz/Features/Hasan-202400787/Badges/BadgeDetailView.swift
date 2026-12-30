//
//  BadgeDetailView.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 26/12/2026.
//

import SwiftUI

/// A locked badge: progress, reward and where to earn it.
struct BadgeDetailView: View {
    let badge: Badge

    @Environment(AppSessionStore.self) private var session

    init(badge: Badge) {
        self.badge = badge
    }

    private var pinState: BadgeRules.PinState {
        BadgeRules.pinState(for: badge, pinnedIDs: session.pinnedBadgeIDs)
    }

    private var canTogglePin: Bool {
        pinState == .pinnable || pinState == .pinned
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.md) {
                BadgeIcon(badge: badge, size: 100)
                    .padding(.top, Theme.Spacing.md)

                Text(badge.title)
                    .font(.title2.bold())

                Text(badge.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                progressCard

                if !badge.rewardText.isEmpty {
                    rewardCard
                }

                VStack(spacing: Theme.Spacing.md) {
                    if !badge.isUnlocked, let action = BadgeRules.action(for: badge) {
                        Button(action.title) {
                            session.badgeAction = action
                            session.selectedTab = action.tab
                        }
                        .buttonStyle(PQAccentButtonStyle())
                    }

                    Button(pinState == .pinned ? "Unpin badge" : "Pin badge") {
                        session.togglePin(badge)
                    }
                    .buttonStyle(PQSecondaryButtonStyle())
                    .disabled(!canTogglePin)

                    if pinState == .full {
                        Text("You can pin up to \(BadgeRules.maxPinned) badges. Unpin one first.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, Theme.Spacing.sm)
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.background)
        .pqNavigationBar("Badge")
        .toolbar(.hidden, for: .tabBar)
    }

    /// How far the player is.
    private var progressCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Text("Progress")
                    .font(.subheadline.bold())
                Spacer()
                Text(BadgeRules.progressText(for: badge))
                    .font(.subheadline.bold())
            }
            ProgressBar(value: badge.progressFraction, fill: Theme.cyan)
            Text(badge.isUnlocked ? "You've unlocked this badge." : BadgeRules.hint(for: badge))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(Theme.Spacing.md)
        .pqCard(shadow: false)
    }

    /// What the badge gives.
    private var rewardCard: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: "star")
            Text("Reward: \(badge.rewardText)")
                .font(.footnote.weight(.semibold))
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.md)
        .pqCard(fill: Theme.highlight, shadow: false)
    }
}

#Preview("Locked") {
    NavigationStack {
        BadgeDetailView(badge: Badge.samples[8])
    }
    .environment(AppSessionStore())
}

#Preview("Unlocked") {
    NavigationStack {
        BadgeDetailView(badge: Badge.samples[0])
    }
    .environment(AppSessionStore())
}
