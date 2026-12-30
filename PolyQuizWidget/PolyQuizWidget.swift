//
//  PolyQuizWidget.swift
//  PolyQuizWidget
//
//  Home Screen widget — Yusuf (202305253)
//  Shows the player's day streak and today's challenge category (small and medium sizes).
//  The data comes from the app (WidgetSnapshot in the App Group); the widget never
//  talks to Firebase. Tapping it opens PolyQuiz.
//

import SwiftUI
import WidgetKit

/// What the widget shows at one moment.
struct StreakEntry: TimelineEntry {
    let date: Date
    let day: WidgetDay?             // nil: not logged in
}

/// Gives iOS the content of the widget and when to refresh it.
struct StreakProvider: TimelineProvider {
    static let sample = WidgetDay(name: "Demo", streak: 4, playedToday: false,
                                  category: "General Knowledge", questionCount: 5)

    func placeholder(in context: Context) -> StreakEntry {
        StreakEntry(date: .now, day: Self.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        let day = WidgetSnapshot.load()?.entry(on: .now)
        completion(StreakEntry(date: .now, day: context.isPreview ? (day ?? Self.sample) : day))
    }

    /// One entry now and one at each of the next two midnights, so the widget
    /// moves on to the next day's challenge even if the app isn't opened.
    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        var dates = [Date.now]
        for offset in 1...2 {
            if let midnight = calendar.date(byAdding: .day, value: offset, to: today) { dates.append(midnight) }
        }
        let entries = dates.map { StreakEntry(date: $0, day: snapshot?.entry(on: $0)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

/// Picks the layout for the widget's size.
struct StreakWidgetView: View {
    let entry: StreakEntry
    @Environment(\.widgetFamily) private var family

    private let navy = Color(red: 0.15, green: 0.21, blue: 0.40)
    private let cyan = Color(red: 0.22, green: 0.91, blue: 0.94)

    var body: some View {
        Group {
            if let day = entry.day {
                if family == .systemMedium { medium(day) } else { small(day) }
            } else {
                loggedOut
            }
        }
        .foregroundStyle(.white)
        .containerBackground(navy, for: .widget)
    }

    /// Small widget: the streak.
    private func small(_ day: WidgetDay) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("PolyQuiz", systemImage: "flame.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(cyan)
            Spacer(minLength: 0)
            Text(day.streakText)
                .font(.title.bold())
                .minimumScaleFactor(0.7)
            Text(day.message)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.8))
            Spacer(minLength: 0)
            Text(day.category ?? "Open PolyQuiz")
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(cyan.opacity(0.25), in: .capsule)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Medium widget: the streak and today's category.
    private func medium(_ day: WidgetDay) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Label("Day streak", systemImage: "flame.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(cyan)
                Text(day.streakText)
                    .font(.largeTitle.bold())
                    .minimumScaleFactor(0.6)
                Text(day.message)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                Text("DAILY CHALLENGE")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(cyan)
                Text(day.category ?? "Open PolyQuiz")
                    .font(.headline)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(day.playedToday ? "Completed ✓" : "\(day.questionCount) questions")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(.white.opacity(0.1), in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(cyan, lineWidth: 1.5))
        }
        .accessibilityElement(children: .combine)
    }

    /// Shown when nobody is logged in.
    private var loggedOut: some View {
        VStack(spacing: 6) {
            Image(systemName: "flame")
                .font(.title)
                .foregroundStyle(cyan)
            Text("Log in to PolyQuiz to see your streak")
                .font(.caption)
                .multilineTextAlignment(.center)
        }
    }
}

/// The streak widget and its sizes.
struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PolyQuizStreak", provider: StreakProvider()) { entry in
            StreakWidgetView(entry: entry)
        }
        .configurationDisplayName("Daily streak")
        .description("Your PolyQuiz streak and today's challenge.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Starts the widget extension.
@main
struct PolyQuizWidgetBundle: WidgetBundle {
    var body: some Widget {
        StreakWidget()
    }
}

#Preview(as: .systemMedium) {
    StreakWidget()
} timeline: {
    StreakEntry(date: .now, day: StreakProvider.sample)
}
