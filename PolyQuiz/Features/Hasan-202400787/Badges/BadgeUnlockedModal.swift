//
//  BadgeUnlockedModal.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 26/12/2026.
//

import SwiftUI

/// "Badge unlocked!" popup shown over a dimmed screen.
struct BadgeUnlockedModal: View {
    let badge: Badge
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()

            VStack(spacing: Theme.Spacing.md) {
                StarburstBadge(icon: badge.icon)
                    .frame(width: 190, height: 190)

                VStack(spacing: Theme.Spacing.xs) {
                    Text("Badge unlocked!")
                        .font(.title.bold())
                    Text("\(badge.title) – \(badge.summary)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Button("Awesome!", action: onDismiss)
                    .buttonStyle(PQPrimaryButtonStyle())
                    .padding(.top, Theme.Spacing.xs)
            }
            .padding(Theme.Spacing.lg)
            .pqCard()
            .padding(.horizontal, Theme.Spacing.lg + Theme.Spacing.xs)
            .accessibilityAddTraits(.isModal)
        }
        .transition(.opacity)
    }
}

#Preview {
    BadgeUnlockedModal(badge: Badge.samples[0], onDismiss: {})
}
