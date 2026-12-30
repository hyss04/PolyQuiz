//
//  DailyChallengeView.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 28/12/2026.
//
//  The screen is UI; streak, questions and the once-a-day rule come from
//  DailyStreak / DailyQuestionSet via AppSessionStore.
//

import SwiftUI

/// Reads the streak from the session store and starts the challenge.
struct DailyChallengeScreen: View {
    @Environment(AppSessionStore.self) private var session
    @State private var showRun = false

    var body: some View {
        let now = Date()

        DailyChallengeView(
            streakDays: session.dailyStreak.currentStreak(asOf: now),
            completedDays: session.dailyStreak.weekCompletion(asOf: now),
            isCompletedToday: session.dailyStreak.hasCompleted(on: now),
            onStart: { showRun = true }
        )
        .pqNavigationBar("Daily Challenge")
        .toolbar(.hidden, for: .tabBar)
        .navigationDestination(isPresented: $showRun) {
            DailyChallengeRunScreen()
        }
    }
}

/// Today's challenge and the days of this week.
struct DailyChallengeView: View {
    let streakDays: Int
    /// Monday to Sunday: true = completed that day.
    let completedDays: [Bool]
    var questionCount: Int = 5
    var isCompletedToday: Bool = false
    var rewardXP: Int = XPRules.dailyChallenge
    var streakBonus: Int = XPRules.dailyStreakBonus
    var onStart: () -> Void = {}

    private let weekdayLetters = ["M", "T", "W", "T", "F", "S", "S"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                streakCard
                infoCard

                Text("Rewards")
                    .font(.title3.bold())
                    .padding(.top, Theme.Spacing.xs)

                HStack(spacing: Theme.Spacing.sm) {
                    PQChip(text: "+\(rewardXP) XP")
                    PQChip(text: "Streak bonus +\(streakBonus)", fill: Theme.warning)
                }
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.background)
        .safeAreaInset(edge: .bottom) {
            Button(isCompletedToday ? "Come back tomorrow" : "Start Challenge", action: onStart)
                .buttonStyle(PQPrimaryButtonStyle())
                .disabled(isCompletedToday)
                .opacity(isCompletedToday ? 0.5 : 1)
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.top, Theme.Spacing.sm)
                .padding(.bottom, Theme.Spacing.md)
                .background(Theme.background)
        }
    }

    // MARK: Pieces

    private var streakCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: "flame")
                    .font(.title3.bold())
                    .foregroundStyle(Theme.danger)
                Text(streakDays > 0 ? "Day \(streakDays) streak" : "Start your streak")
                    .font(.title3.bold())
            }

            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { index in
                    dayCircle(letter: weekdayLetters[index], isDone: isDone(index))
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(Theme.Spacing.md)
        .pqCard(fill: Theme.highlight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(streakSummary))
    }

    private var streakSummary: String {
        let title = streakDays > 0 ? "Day \(streakDays) streak" : "No streak yet"
        let doneCount = completedDays.filter { $0 }.count
        return "\(title). \(doneCount) of 7 days completed this week."
    }

    private func isDone(_ index: Int) -> Bool {
        completedDays.indices.contains(index) && completedDays[index]
    }

    /// One day of the week, filled when it was done.
    private func dayCircle(letter: String, isDone: Bool) -> some View {
        VStack(spacing: Theme.Spacing.xs) {
            ZStack {
                Circle().fill(isDone ? Theme.cyan : Theme.surface)
                Circle().stroke(Theme.navy, lineWidth: Theme.border)
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.caption.bold())
                        .foregroundStyle(Theme.navy)
                }
            }
            .frame(width: 30, height: 30)

            Text(letter)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    /// Explains when the next challenge starts.
    private var infoCard: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.sm) {
            Image(systemName: "clock")
                .font(.body)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(questionCount) questions · same for everyone")
                    .font(.footnote.bold())
                NextChallengeCountdown()
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.md)
        .pqCard(shadow: false)
        .accessibilityElement(children: .combine)
    }
}

/// "New challenge in 08:12:44": counts down to the next local midnight.
struct NextChallengeCountdown: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text("New challenge in \(Self.remainingText(from: context.date))")
        }
    }

    static func remainingText(from now: Date) -> String {
        let next = DailyQuestionSet.calendar.nextDate(
            after: now,
            matching: DateComponents(hour: 0, minute: 0, second: 0),
            matchingPolicy: .nextTime
        ) ?? now
        let seconds = max(Int(next.timeIntervalSince(now)), 0)
        return String(format: "%02d:%02d:%02d", seconds / 3600, (seconds % 3600) / 60, seconds % 60)
    }
}

#Preview {
    NavigationStack {
        DailyChallengeScreen()
    }
    .environment(AppSessionStore())
}
