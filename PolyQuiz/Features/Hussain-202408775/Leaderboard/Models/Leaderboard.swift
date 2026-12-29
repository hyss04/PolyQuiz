import SwiftUI

enum LeaderboardScope: String, CaseIterable, Identifiable {
    case global = "Global"
    case friends = "Friends"
    case category = "Category"
    var id: String { rawValue }
}

enum LeaderboardPeriod: String, CaseIterable, Identifiable {
    case weekly = "Weekly"
    case monthly = "Monthly"
    case allTime = "All-time"
    var id: String { rawValue }
}

enum QuizCategoryOption: String, CaseIterable, Identifiable {
    case reasoning = "Reasoning"
    case bahrain = "Bahrain"
    case science = "Science"
    case memory = "Memory"
    case language = "Language"
    case general = "General Knowledge"
    var id: String { rawValue }
}

enum LeaderboardLoadState: Equatable {
    case loading
    case loaded
    case empty(String)
    case error(String)
}
