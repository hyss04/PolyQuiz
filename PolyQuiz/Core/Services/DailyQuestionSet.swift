//
//  DailyQuestionSet.swift
//  PolyQuiz
//
//  Created by Hasan Helal on 28/12/2026.
//
//  "Same for everyone": the questions depend only on the date, so every
//  device gets the same 5 on the same day. Replace with a server-chosen
//  set (Firestore) later.
//

import Foundation

/// Picks the questions of the daily challenge.
enum DailyQuestionSet {
    /// One calendar for every phone, so everyone gets the same set.
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Bahrain") ?? .current
        return c
    }()

    /// The same questions for everyone on the same day.
    static func questions(
        for date: Date,
        count: Int = 5,
        calendar: Calendar = DailyQuestionSet.calendar
    ) -> [QuizQuestion] {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let seed = UInt64((parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0))
        var generator = DailySeededGenerator(seed: seed)

        // The list is in the same order on every phone, so the shuffle is identical everywhere.
        return Array(SharedQuestionBank.original.shuffled(using: &generator)
            .compactMap { SharedQuestionBank.question($0.id) }
            .prefix(count))
    }
}

/// Small deterministic random generator (SplitMix64).
struct DailySeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
