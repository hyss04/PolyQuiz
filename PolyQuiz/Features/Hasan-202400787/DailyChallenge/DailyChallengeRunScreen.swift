//
//  DailyChallengeRunScreen.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 28/12/2026.
//
//  Plays today's 5 questions with the same Question screen as Practice,
//  then swaps in the "Perfect day!" screen in place (no extra navigation).
//

import SwiftUI

/// Plays today's questions, then shows the result.
struct DailyChallengeRunScreen: View {
    @Environment(AppSessionStore.self) private var session
    @Environment(SessionStore.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var practice: PracticeSession?
    @State private var outcome: DailyOutcome?

    var body: some View {
        Group {
            if let outcome {
                PerfectDayView(
                    score: outcome.score,
                    total: outcome.total,
                    streakDays: outcome.streakDays,
                    xpEarned: outcome.xpEarned,
                    title: outcome.isPerfect ? "Perfect day!" : "Challenge complete!",
                    streakNote: outcome.isNewBestStreak ? "New personal best" : "Keep it going!",
                    onContinue: { dismiss() }
                )
            } else if let practice {
                PracticeQuestionView(session: practice) { result in
                    finish(with: result)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.background)
                    .pqNavigationBar("Daily Challenge")
            }
        }
        .task { start() }
    }

    /// Loads today's questions once.
    private func start() {
        guard practice == nil, outcome == nil else { return }

        if let run = session.dailyRun, DailyQuestionSet.calendar.isDateInToday(session.dailyRunDate) {
            practice = run
            return
        }
        let questions = DailyQuestionSet.questions(for: Date())
        guard !questions.isEmpty, !session.dailyStreak.hasCompleted(on: Date()) else {
            dismiss()
            return
        }
        practice = PracticeSession(
            category: .generalKnowledge,
            difficulty: .medium,
            timed: false,
            questions: questions,
            mode: .dailyChallenge
        )
        session.dailyRun = practice
        session.dailyRunDate = Date()
    }

    private func finish(with played: PracticeResult) {
        session.dailyRun = nil
        if let result = session.completeDailyChallenge(correct: played.correct, total: played.total) {
            account.save(played)
            outcome = result
        } else {
            dismiss() // already played today
        }
    }
}
