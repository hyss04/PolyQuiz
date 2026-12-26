//
//  ProgressBar.swift
//  PolyQuiz
//
//  Shared bar used by Badges, Level & XP, Practice and Daily Challenge.
//

import SwiftUI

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
        .accessibilityElement()
        .accessibilityValue(Text("\(Int((min(max(value, 0), 1) * 100).rounded())) percent"))
    }
}

#Preview {
    VStack(spacing: Theme.Spacing.md) {
        ProgressBar(value: 0.58)
        ProgressBar(value: 0.83, fill: Theme.cyan)
    }
    .padding()
}
