import Foundation

/// A player's points per category, saved on their own users/{uid} document under `leaderboard`.
/// Other players can't read someone's games, so each app publishes only these totals.
struct LeaderboardScore: Codable, Equatable {
    static let pointsPerCorrectAnswer = 100

    var week: String
    var month: String
    var weekly: [String: Int]
    var monthly: [String: Int]
    var allTime: [String: Int]

    init(results: [GameResult], now: Date = .now) {
        week = LeaderboardPeriod.weekKey(now)
        month = LeaderboardPeriod.monthKey(now)
        let thisWeek = week, thisMonth = month
        weekly = Self.points(results.filter { LeaderboardPeriod.weekKey($0.playedAt) == thisWeek })
        monthly = Self.points(results.filter { LeaderboardPeriod.monthKey($0.playedAt) == thisMonth })
        allTime = Self.points(results)
    }

    /// Points for one period. Totals from an earlier week or month count as 0.
    func points(period: LeaderboardPeriod, category: String?, now: Date = .now) -> Int {
        let totals: [String: Int]
        switch period {
        case .weekly: totals = week == LeaderboardPeriod.weekKey(now) ? weekly : [:]
        case .monthly: totals = month == LeaderboardPeriod.monthKey(now) ? monthly : [:]
        case .allTime: totals = allTime
        }
        if let category { return totals[category] ?? 0 }
        return totals.values.reduce(0, +)
    }

    /// Room and tournament games count the points earned in the game (speed bonus included).
    /// Practice games, and games saved before points were kept, count 100 per correct answer.
    private static func points(_ results: [GameResult]) -> [String: Int] {
        results.reduce(into: [:]) { $0[$1.category, default: 0] += $1.points ?? $1.score * pointsPerCorrectAnswer }
    }
}

extension LeaderboardPeriod {
    /// The same calendar on every phone, so everyone's week starts at the same moment.
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "Asia/Bahrain") ?? .gmt
        return calendar
    }()

    static func weekKey(_ date: Date) -> String {
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return "\(parts.yearForWeekOfYear ?? 0)-W\(parts.weekOfYear ?? 0)"
    }

    static func monthKey(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)"
    }

    /// The next 12 AM in Bahrain, when the leaderboard refreshes.
    static func nextMidnight(after now: Date = .now) -> Date {
        calendar.dateInterval(of: .day, for: now)?.end ?? now.addingTimeInterval(86_400)
    }

    /// "Resets in 2d 4h", or nil for All-time.
    func resetText(now: Date = .now) -> String? {
        let unit: Calendar.Component
        switch self {
        case .weekly: unit = .weekOfYear
        case .monthly: unit = .month
        case .allTime: return nil
        }
        guard let end = Self.calendar.dateInterval(of: unit, for: now)?.end else { return nil }
        let left = Self.calendar.dateComponents([.day, .hour], from: now, to: end)
        return "Resets in \(left.day ?? 0)d \(left.hour ?? 0)h"
    }
}
