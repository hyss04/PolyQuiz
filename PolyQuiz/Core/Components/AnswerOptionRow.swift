//
//  AnswerOptionRow.swift
//  PolyQuiz
//
//  One answer choice: "A  Manama". Used by Practice now, and by Rooms /
//  Tournaments / Daily Challenge later.
//

import SwiftUI

/// How an answer looks: normal, correct, wrong or faded.
enum AnswerState {
    case idle
    case correct
    case wrong
    case dimmed
}

/// One answer with its letter.
struct AnswerOptionRow: View {
    let letter: String
    let text: String
    var state: AnswerState = .idle
    var action: () -> Void = {}

    /// Background colour for the state.
    private var fill: Color {
        switch state {
        case .idle: return Theme.surface
        case .correct: return Theme.success
        case .wrong: return Theme.danger
        case .dimmed: return Theme.muted.opacity(0.35)
        }
    }

    private var textColor: Color {
        switch state {
        case .idle: return Theme.ink
        case .correct, .wrong: return .white
        case .dimmed: return .secondary
        }
    }

    private var stateDescription: String {
        switch state {
        case .idle, .dimmed: return ""
        case .correct: return ", correct answer"
        case .wrong: return ", your answer, incorrect"
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.sm) {
                Text(letter)
                    .font(.caption.bold())
                    .foregroundStyle(state == .dimmed ? Color.secondary : Theme.ink)
                    .frame(width: 28, height: 28)
                    .background(state == .dimmed ? Theme.highlight : Theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(state == .dimmed ? Theme.muted : Theme.outline, lineWidth: Theme.border)
                    )

                Text(text)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(textColor)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if state == .correct {
                    Image(systemName: "checkmark")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                } else if state == .wrong {
                    Image(systemName: "xmark")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                }
            }
            .padding(Theme.Spacing.md)
            .pqCard(fill: fill, shadow: state != .dimmed)
        }
        .buttonStyle(.plain)
        // Once the answer is revealed the rows stop reacting to taps.
        .allowsHitTesting(state == .idle)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(letter), \(text)\(stateDescription)"))
        .accessibilityAddTraits(.isButton)
    }
}

#Preview {
    VStack(spacing: Theme.Spacing.md) {
        AnswerOptionRow(letter: "A", text: "Manama", state: .correct)
        AnswerOptionRow(letter: "B", text: "Muharraq", state: .wrong)
        AnswerOptionRow(letter: "C", text: "Riffa", state: .dimmed)
        AnswerOptionRow(letter: "D", text: "Isa Town")
    }
    .padding()
    .background(Theme.background)
}
