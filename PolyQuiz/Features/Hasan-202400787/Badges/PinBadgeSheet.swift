//
//  PinBadgeSheet.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 26/12/2026.
//

import SwiftUI

/// "Pin to profile?" bottom sheet.
struct PinBadgeSheet: View {
    let badge: Badge
    let pinState: BadgeRules.PinState
    let onConfirm: () -> Void
    let onCancel: () -> Void

    private var isUnpin: Bool { pinState == .pinned }
    private var canConfirm: Bool { pinState == .pinnable || pinState == .pinned }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text(isUnpin ? "Unpin from profile?" : "Pin to profile?")
                .font(.title3.bold())

            HStack(spacing: Theme.Spacing.md) {
                BadgeIcon(badge: badge, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(badge.title)
                        .font(.headline)
                    Text(badge.summary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            if pinState == .full {
                Text("You can pin up to \(BadgeRules.maxPinned) badges. Unpin one first.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: Theme.Spacing.md) {
                Button(isUnpin ? "Unpin" : "Pin", action: onConfirm)
                    .buttonStyle(PQPrimaryButtonStyle())
                    .disabled(!canConfirm)

                Button("Cancel", action: onCancel)
                    .buttonStyle(PQSecondaryButtonStyle())
            }
            .padding(.top, Theme.Spacing.xs)
        }
        .padding(Theme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.surface)
    }
}

#Preview {
    PinBadgeSheet(
        badge: Badge.samples[0],
        pinState: .pinnable,
        onConfirm: {},
        onCancel: {}
    )
}
