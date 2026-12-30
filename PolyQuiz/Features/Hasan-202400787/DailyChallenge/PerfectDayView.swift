//
//  PerfectDayView.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 28/12/2026.
//
//  UI only: the numbers are passed in by whoever shows it.
//

import SwiftUI

/// Result of the daily challenge with the streak.
struct PerfectDayView: View {
    let score: Int
    let total: Int
    let streakDays: Int
    let xpEarned: Int
    var title: String = "Perfect day!"
    var streakNote: String = "New personal best"
    var onContinue: () -> Void = {}


    var body: some View {
        VStack(spacing: Theme.Spacing.md) {
            Spacer(minLength: 0)

            burst

            streakCard

            PQChip(text: "+\(xpEarned) XP")
                .scaleEffect(1.25)
                .padding(.top, Theme.Spacing.xs)

            Spacer(minLength: 0)

            VStack(spacing: Theme.Spacing.md) {
                Button("Continue", action: onContinue)
                    .buttonStyle(PQPrimaryButtonStyle())
                ShareLink("Share result", item: "I scored \(score)/\(total) on today's PolyQuiz Daily Challenge!")
                    .buttonStyle(PQSecondaryButtonStyle())
            }
        }
        .padding(Theme.Spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }

    /// The star behind the result.
    private var burst: some View {
        ZStack {
            BadgeStarburstShape(points: 10, innerRatio: 0.62).fill(Theme.cyan)
            BadgeStarburstShape(points: 10, innerRatio: 0.62)
                .stroke(Theme.outline, style: StrokeStyle(lineWidth: 3, lineJoin: .round))

            VStack(spacing: Theme.Spacing.xs) {
                Text("\(score) / \(total)")
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.navy)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(title)
                    .font(.title3.bold())
                    .foregroundStyle(Theme.navy)
            }
        }
        .frame(maxWidth: 320)
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title) \(score) out of \(total)"))
    }

    /// Days in a row.
    private var streakCard: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: "flame")
                .font(.title3.bold())
                .foregroundStyle(Theme.danger)
            VStack(alignment: .leading, spacing: 1) {
                Text("Streak: \(streakDays) \(streakDays == 1 ? "day" : "days")")
                    .font(.subheadline.bold())
                Text(streakNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.md)
        .frame(maxWidth: 240)
        .pqCard()
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        PerfectDayView(score: 5, total: 5, streakDays: 4, xpEarned: 80)
    }
}
