import Foundation

/// How hard the AI should make the questions.
enum AIDifficultyOption: String, CaseIterable, Identifiable {
    case easy = "Easy"
    case medium = "Medium"
    case hard = "Hard"
    var id: String { rawValue }
}
