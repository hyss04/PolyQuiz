//
//  Buttons.swift
//  PolyQuiz
//
//  Button styles from the design: navy primary, outlined secondary,
//  cyan accent. All three show a muted look when `.disabled(true)`.
//

import SwiftUI

private struct PQButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let fill: Color
    let foreground: Color

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)

        configuration.label
            .font(.headline)
            .foregroundStyle(isEnabled ? foreground : Color.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .padding(.horizontal, Theme.Spacing.md)
            .background(isEnabled ? fill.opacity(configuration.isPressed ? 0.82 : 1.0) : Theme.muted.opacity(0.4))
            .clipShape(shape)
            .overlay(
                shape.stroke(isEnabled ? Theme.ink : Theme.muted, lineWidth: Theme.border)
            )
            .background {
                if isEnabled {
                    shape
                        .fill(Theme.ink.opacity(0.85))
                        .offset(x: Theme.shadowOffset, y: Theme.shadowOffset)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct PQPrimaryButtonStyle: ButtonStyle {
    var fill: Color = Theme.navy

    func makeBody(configuration: Configuration) -> some View {
        PQButtonBody(configuration: configuration, fill: fill, foreground: .white)
    }
}

/// White button with a dark outline ("Back to Categories", "Cancel", "Share result").
struct PQSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PQButtonBody(configuration: configuration, fill: Theme.surface, foreground: Theme.ink)
    }
}

/// Cyan call-to-action ("Go to Daily Challenge").
struct PQAccentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PQButtonBody(configuration: configuration, fill: Theme.cyan, foreground: Theme.ink)
    }
}
