//
//  BadgeIcon.swift
//  PolyQuiz
//
//  The round badge icon. Shared because Profile (pinned badges) and
//  Leaderboard will show it too.
//

import SwiftUI

/// Round badge picture, grey while it is locked.
struct BadgeIcon: View {
    let badge: Badge
    var size: CGFloat = 52

    var body: some View {
        ZStack {
            Circle()
                .fill(badge.isUnlocked ? Theme.cyan : Theme.muted.opacity(0.6))
            Circle()
                .stroke(Theme.outline, lineWidth: Theme.border)

            Image(systemName: badge.isUnlocked ? badge.icon : "lock")
                .font(.system(size: size * 0.4))
                .foregroundStyle(badge.isUnlocked ? Theme.navy : Color.secondary)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: Theme.Spacing.md) {
        BadgeIcon(badge: Badge.samples[0])
        BadgeIcon(badge: Badge.samples[8], size: 100)
    }
    .padding()
}
