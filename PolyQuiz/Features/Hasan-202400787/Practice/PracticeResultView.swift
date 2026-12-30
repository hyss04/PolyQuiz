//
//  PracticeResultView.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 19/12/2026.
//

import SwiftUI

/// Score, XP and the answers after a practice game.
struct PracticeResultView: View {
    let result: PracticeResult
    var quiz: PlayableQuiz?
    let onNextLevel: () -> Void
    let onBack: () -> Void

    @State private var expanded: Set<String> = []
    @Environment(SessionStore.self) private var account: SessionStore?     // nil in previews

    init(
        result: PracticeResult,
        quiz: PlayableQuiz? = nil,
        onNextLevel: @escaping () -> Void = {},
        onBack: @escaping () -> Void = {}
    ) {
        self.result = result
        self.quiz = quiz
        self.onNextLevel = onNextLevel
        self.onBack = onBack
    }

    private var nextLevelTitle: String {
        if result.nextDifficulty == result.difficulty { return "Practice Again" }
        return result.nextDifficulty.rank > result.difficulty.rank ? "Practice Next Level" : "Practice Easier Level"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                scoreHeader
                performanceCard

                Text("Review answers")
                    .font(.title3.bold())
                    .padding(.top, Theme.Spacing.xs)

                VStack(spacing: Theme.Spacing.sm) {
                    ForEach(Array(result.answers.enumerated()), id: \.element.id) { index, answer in
                        reviewRow(number: index + 1, answer: answer)
                    }
                }

                VStack(spacing: Theme.Spacing.md) {
                    Button(nextLevelTitle, action: onNextLevel)
                        .buttonStyle(PQPrimaryButtonStyle())
                    Button("Back to Categories", action: onBack)
                        .buttonStyle(PQSecondaryButtonStyle())
                }
                .padding(.top, Theme.Spacing.sm)

                if let quiz, !quiz.isReadyMade, quiz.creatorID != account?.user?.id {
                    ReportQuizButton(quizID: quiz.id, title: quiz.title)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.background)
        .pqNavigationBar("Practice Result")
        .toolbar(.hidden, for: .tabBar)
    }

    // MARK: Pieces

    private var scoreHeader: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Text("\(result.correct) / \(result.total)")
                .font(.system(size: 56, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.navyLink)
            Text("\(quiz.map { "\($0.title) · " } ?? "")\(result.category.rawValue) · \(result.difficulty.rawValue)\(result.timed ? " · Timed" : "")")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.sm)
        .accessibilityElement(children: .combine)
    }

    /// Correct answers as a bar.
    private var performanceCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Text("Performance")
                    .font(.subheadline.bold())
                Spacer()
                PQChip(text: "+\(result.xpEarned) XP")
            }
            ProgressBar(value: result.fraction)
            Text("\(result.fraction.percentageText) correct → Next level: \(result.nextDifficulty.rawValue.uppercased())")
                .font(.footnote.bold())
        }
        .padding(Theme.Spacing.md)
        .pqCard()
    }

    /// One answer; a tap shows the explanation.
    private func reviewRow(number: Int, answer: PracticeResult.Answer) -> some View {
        let isOpen = expanded.contains(answer.id)

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Button {
                withAnimation(.easeOut(duration: 0.2)) {
                    if isOpen { expanded.remove(answer.id) } else { expanded.insert(answer.id) }
                }
            } label: {
                HStack(spacing: Theme.Spacing.sm) {
                    Image(systemName: answer.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(answer.isCorrect ? Theme.success : Theme.danger)
                        .accessibilityLabel(Text(answer.isCorrect ? "Correct" : "Incorrect"))

                    Text("Q\(number) · \(answer.prompt)")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(isOpen ? nil : 1)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Image(systemName: "chevron.right")
                        .font(.footnote.bold())
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                }
            }
            .buttonStyle(.plain)

            if isOpen {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text("Correct answer: \(answer.correctAnswer)")
                        .font(.footnote.bold())
                    if !answer.isCorrect {
                        Text(answer.selectedAnswer.map { "Your answer: \($0)" } ?? "Time ran out")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if let explanation = answer.explanation {
                        Text(explanation)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    ReportQuestionButton(question: answer.prompt)
                }
                .padding(.leading, 30)
            }
        }
        .padding(Theme.Spacing.md)
        .pqCard(shadow: false)
    }
}

#Preview {
    NavigationStack {
        PracticeResultView(
            result: PracticeResult(
                category: .bahrain,
                difficulty: .medium,
                timed: false,
                answers: [
                    .init(id: "1", prompt: "What is the capital of Bahrain?", correctAnswer: "Manama", selectedAnswer: "Manama", explanation: "Manama is the capital."),
                    .init(id: "2", prompt: "What is the currency of Bahrain?", correctAnswer: "Bahraini Dinar", selectedAnswer: "Bahraini Riyal", explanation: "The dinar is the currency."),
                    .init(id: "3", prompt: "Which ancient civilisation is Bahrain associated with?", correctAnswer: "Dilmun", selectedAnswer: nil, explanation: nil)
                ],
                xpEarned: 10,
                nextDifficulty: .easy
            )
        )
    }
}
