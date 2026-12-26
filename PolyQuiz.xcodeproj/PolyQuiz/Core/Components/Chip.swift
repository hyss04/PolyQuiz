//
//  Chip.swift
//  PolyQuiz
//
//  Small outlined pill: "Level 5", "+50 XP", "Streak bonus +20".
//

import SwiftUI

struct PQChip: View {
    let text: String
    var fill: Color = Theme.cyan

    var body: some View {
        Text(text)
            .font(.caption.bold())
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.vertical, 3)
            .background(fill)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Theme.ink, lineWidth: Theme.border))
    }
}
