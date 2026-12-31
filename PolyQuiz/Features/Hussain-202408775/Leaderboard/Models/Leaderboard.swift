import SwiftUI

/// Who is ranked: everyone, friends or one category.
enum LeaderboardScope: String, CaseIterable, Identifiable {
    case global = "Global"
    case friends = "Friends"
    case category = "Category"
    var id: String { rawValue }
}

/// Which games count.
enum LeaderboardPeriod: String, CaseIterable, Identifiable {
    case weekly = "Weekly"
    case monthly = "Monthly"
    case allTime = "All-time"
    var id: String { rawValue }
}

/// The categories that can be ranked.
enum QuizCategoryOption: String, CaseIterable, Identifiable {
    case general = "General Knowledge"
    case bahrain = "Bahrain"
    case science = "Science"
    case math = "Math"
    case history = "History"
    case sports = "Sports"
    var id: String { rawValue }
}

/// What the list shows.
enum LeaderboardLoadState: Equatable {
    case loading
    case loaded
    case empty(String)
    case error(String)
}
