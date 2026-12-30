//
//  LevelXPView.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 26/12/2026.
//

import SwiftUI

/// Reads the player's XP from the session store.
struct LevelXPScreen: View {
    @Environment(AppSessionStore.self) private var session

    var body: some View {
        LevelXPView(progress: XPRules.progress(forXP: session.currentUser?.xp ?? 0))
            .pqNavigationBar("Level & XP")
    }
}

/// The player's level, how to earn XP and what each level unlocks.
struct LevelXPView: View {
    let progress: XPRules.Progress

    /// The most recent unlock the player has, plus the next two to come.
    private var visibleUnlocks: [XPRules.Unlock] {
        let reached = XPRules.unlocks.filter { $0.level <= progress.level }.suffix(1)
        let upcoming = XPRules.unlocks.filter { $0.level > progress.level }.prefix(2)
        return Array(reached) + Array(upcoming)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                levelCard

                Text("Unlocks")
                    .font(.title3.bold())
                    .padding(.top, Theme.Spacing.xs)

                VStack(spacing: Theme.Spacing.sm) {
                    ForEach(visibleUnlocks) { unlock in
                        unlockRow(unlock)
                    }
                }

                Text("How to earn XP")
                    .font(.title3.bold())
                    .padding(.top, Theme.Spacing.xs)

                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    earnRow(xp: XPRules.perCorrectAnswer, text: "per correct answer")
                    earnRow(xp: XPRules.dailyChallenge, text: "daily challenge")
                    earnRow(xp: XPRules.roomWin, text: "winning a room")
                }
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.background)
    }

    /// Level, XP and the bar to the next level.
    private var levelCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text("Level \(progress.level)")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                Spacer()
                Text(XPRules.title(forLevel: progress.level))
                    .font(.headline)
            }

            ProgressBar(value: progress.fraction, fill: Theme.cyan)

            HStack {
                Text("\(progress.xp.formatted()) / \(progress.nextLevelXP.formatted()) XP")
                    .font(.caption.bold())
                Spacer()
                Text("\(progress.xpToNextLevel.formatted()) XP to Level \(progress.level + 1)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(Theme.Spacing.md)
        .pqCard(fill: Theme.highlight)
        .accessibilityElement(children: .combine)
    }

    /// One reward and the level it needs.
    private func unlockRow(_ unlock: XPRules.Unlock) -> some View {
        let isUnlocked = unlock.level <= progress.level

        return HStack(spacing: Theme.Spacing.sm) {
            ZStack {
                Circle().fill(isUnlocked ? Theme.cyan : Theme.muted.opacity(0.6))
                Circle().stroke(Theme.outline, lineWidth: Theme.border)
                Image(systemName: isUnlocked ? "checkmark" : "lock")
                    .font(.caption.bold())
                    .foregroundStyle(isUnlocked ? Theme.navy : Color.secondary)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 1) {
                Text("Level \(unlock.level)")
                    .font(.footnote.bold())
                Text(unlock.reward)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.sm)
        .pqCard(shadow: false)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(isUnlocked ? "Unlocked" : "Locked"))
    }

    private func earnRow(xp: Int, text: String) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            PQChip(text: "+\(xp)")
                .frame(minWidth: 56)
            Text(text)
                .font(.footnote)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        LevelXPView(progress: XPRules.progress(forXP: 1240))
            .pqNavigationBar("Level & XP")
    }
}
