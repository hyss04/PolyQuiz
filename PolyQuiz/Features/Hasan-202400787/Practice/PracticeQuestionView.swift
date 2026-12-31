//
//  PracticeQuestionView.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 19/12/2026.
//

import SwiftUI

// MARK: - Question screen

struct PracticeQuestionView: View {
    let session: PracticeSession
    let explanationProvider: any ExplanationProvider
    let onFinish: (PracticeResult) -> Void

    @State private var explanation: ExplanationState = .idle
    @State private var confirmQuit = false
    @Environment(\.dismiss) private var dismiss

    init(
        session: PracticeSession,
        explanationProvider: any ExplanationProvider = SampleExplanationProvider(),
        onFinish: @escaping (PracticeResult) -> Void
    ) {
        self.session = session
        self.explanationProvider = explanationProvider
        self.onFinish = onFinish
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                header

                Text(session.currentQuestion.prompt)
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Theme.Spacing.md)
                    .pqCard()

                if let picture = session.currentQuestion.imageData {
                    QuestionPicture(data: picture)
                }

                if session.currentQuestion.isTyped {
                    TypedAnswerField(phase: session.typedPhase) { session.submit(typed: $0) }
                        .id(session.currentIndex)        // an empty box for every question
                } else {
                    ForEach(Array(session.currentQuestion.options.enumerated()), id: \.offset) { index, option in
                        AnswerOptionRow(
                            letter: letter(for: index),
                            text: option,
                            state: session.state(forOption: index)
                        ) {
                            session.select(index)
                        }
                    }
                }

                if session.isRevealed {
                    ExplanationCard(state: explanation)
                }

                Text("Score \(session.correctCount) / \(session.answeredCount)")
                    .font(.footnote.bold())

                Button(session.isLast ? "See Results" : "Next Question") {
                    if let result = session.next() {
                        onFinish(result)
                    }
                }
                .buttonStyle(PQPrimaryButtonStyle())
                .disabled(!session.isRevealed)
            }
            .padding(Theme.Spacing.md)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
        .pqNavigationBar("Question \(session.currentIndex + 1) of \(session.total)")
        .toolbar(.hidden, for: .tabBar)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Back", systemImage: "chevron.left") { confirmQuit = true }
            }
        }
        .alert("Leave this quiz?", isPresented: $confirmQuit) {
            Button("Leave", role: .destructive) { dismiss() }
            Button("Stay", role: .cancel) {}
        } message: {
            Text(session.mode == .dailyChallenge
                 ? "You can resume while the app stays open."
                 : "Your progress in this quiz will be lost.")
        }
        .task(id: session.currentIndex) { await runTimer() }
        .task(id: session.revision) { await loadExplanation() }
    }

    /// Category, timer and progress.
    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack {
                Text(session.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if session.timed {
                    PQChip(
                        text: "0:\(String(format: "%02d", session.timeRemaining))",
                        fill: session.timeRemaining <= 5 && !session.isRevealed ? Theme.warning : Theme.cyan
                    )
                }
            }
            ProgressBar(value: Double(session.currentIndex + 1) / Double(max(session.total, 1)))
        }
    }

    private func letter(for index: Int) -> String {
        String(UnicodeScalar(UInt8(65 + min(index, 25))))
    }

    // MARK: Async work

    /// Counts down once per second in timed mode; runs out = wrong answer.
    private func runTimer() async {
        guard session.timed else { return }
        while !session.isRevealed && session.timeRemaining > 0 {
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { return }
            session.tick()
        }
        if !session.isRevealed {
            session.timeOut()
        }
    }

    /// Shows the explanation after the answer.
    private func loadExplanation() async {
        guard session.isRevealed else {
            explanation = .idle
            return
        }
        explanation = .loading
        do {
            let text = try await explanationProvider.explanation(
                for: session.currentQuestion,
                selectedAnswer: session.selectedAnswer
            )
            if !Task.isCancelled { explanation = .ready(text) }
        } catch {
            if !Task.isCancelled { explanation = .unavailable }
        }
    }
}

// MARK: - AI explanation card

struct ExplanationCard: View {
    let state: ExplanationState

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs + 2) {
            Label("AI Explanation", systemImage: "sparkles")
                .font(.subheadline.bold())

            switch state {
            case .idle, .loading:
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    skeletonBar
                    skeletonBar.padding(.trailing, 60)
                    skeletonBar.padding(.trailing, 120)
                }
                Text("Generating explanation…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .ready(let text):
                Text(text)
                    .font(.footnote)
            case .unavailable:
                Text("An explanation isn't available right now.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.md)
        .pqCard(fill: Theme.highlight, shadow: false)
        .accessibilityElement(children: .combine)
    }

    private var skeletonBar: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Theme.muted.opacity(0.5))
            .frame(height: 8)
    }
}

#Preview("Question") {
    NavigationStack {
        PracticeQuestionView(
            session: PracticeSession(
                category: .bahrain,
                difficulty: .medium,
                timed: true,
                questions: Array(SharedQuestionBank.questions(in: .bahrain).prefix(4))
            ),
            onFinish: { _ in }
        )
    }
}

#Preview("Explanation states") {
    VStack(spacing: Theme.Spacing.md) {
        ExplanationCard(state: .loading)
        ExplanationCard(state: .ready("Manama is Bahrain's capital and largest city."))
    }
    .padding()
    .background(Theme.background)
}
