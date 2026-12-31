//
//  TypedAnswerField.swift
//  PolyQuiz
//
//  Shared by Practice, Rooms and Tournaments: the box for "Type answer" questions
//  and the picture of a question.
//

import SwiftUI

/// Where the player types the answer; shows how it went after it is sent.
struct TypedAnswerField: View {
    /// What the field shows now.
    enum Phase: Equatable {
        case answering
        /// Sent, but the result is not shown yet (Rooms waits for the others).
        case sent(String)
        /// `answer` is nil when the time ran out.
        case revealed(answer: String?, isCorrect: Bool, correct: String)
    }

    let phase: Phase
    let onSubmit: (String) -> Void

    @State private var text = ""

    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        switch phase {
        case .answering:
            VStack(spacing: Theme.Spacing.sm) {
                TextField("Type your answer", text: $text)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(send)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 50)
                    .pqCard()

                Button("Submit Answer", action: send)
                    .buttonStyle(PQPrimaryButtonStyle())
                    .disabled(isEmpty)
            }
        case .sent(let answer):
            row("Your answer: \(answer)", icon: "clock", fill: Theme.action)
        case .revealed(let answer, let isCorrect, let correct):
            VStack(spacing: Theme.Spacing.sm) {
                if let answer, !isCorrect {
                    row("Your answer: \(answer)", icon: "xmark", fill: Theme.danger)
                }
                row("Correct answer: \(correct)", icon: "checkmark", fill: Theme.success)
            }
        }
    }

    private func send() {
        guard !isEmpty else { return }
        onSubmit(text)
    }

    /// One coloured line, like an answer button after the answer.
    private func row(_ text: String, icon: String, fill: Color) -> some View {
        HStack(spacing: 12) {
            Text(text)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: icon).font(.subheadline.bold()).accessibilityHidden(true)
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(minHeight: 50)
        .pqCard(fill: fill)
        .accessibilityElement(children: .combine)
    }
}

/// The picture of a question.
struct QuestionPicture: View {
    /// nil while it is loading, or when it could not be loaded.
    let data: Data?
    var didFail = false

    var body: some View {
        Group {
            if let data, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 8))
                    .frame(maxWidth: .infinity, maxHeight: 200)
                    .accessibilityLabel("Question picture")
            } else if didFail || data != nil {
                Label("The picture could not be loaded.", systemImage: "photo")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            } else {
                ProgressView("Loading picture…")
                    .font(.caption)
                    .frame(maxWidth: .infinity, minHeight: 120)
            }
        }
    }
}

#Preview("Type answer") {
    VStack(spacing: 24) {
        TypedAnswerField(phase: .answering) { _ in }
        TypedAnswerField(phase: .sent("Manama")) { _ in }
        TypedAnswerField(phase: .revealed(answer: "Riffa", isCorrect: false, correct: "Manama")) { _ in }
        QuestionPicture(data: nil, didFail: true)
    }
    .padding()
    .background(Theme.background)
}
