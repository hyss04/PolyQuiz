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

    var resetCountdownText: String {
        switch self {
        case .reasoning: return "Reasoning board resets in 2d 4h"
        case .bahrain: return "Bahrain board resets in 3d 11h"
        case .science: return "Science board resets in 1d 18h"
        case .memory: return "Memory board resets in 4d 6h"
        case .language: return "Language board resets in 5d 2h"
        case .general: return "General board resets in 2d 12h"
        }
    }
}

enum LeaderboardLoadState: Equatable {
    case loading
    case loaded
    case empty(String)
    case error(String)
}
