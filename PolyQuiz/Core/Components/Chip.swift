//
//  Chip.swift
//  PolyQuiz
//
//  Small outlined pill: "Level 5", "+50 XP", "Streak bonus +20".
//

import SwiftUI

/// Small rounded label.
struct PQChip: View {
    let text: String
    var fill: Color = Theme.cyan

    var body: some View {
        Text(text)
            .font(.caption.bold())
            .foregroundStyle(Theme.navy)     // the fills are light colours in dark mode too
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.vertical, 3)
            .background(fill)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Theme.outline, lineWidth: Theme.border))
    }
}
