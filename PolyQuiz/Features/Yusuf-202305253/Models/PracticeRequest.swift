//
//  PracticeRequest.swift
//  PolyQuiz
//
//  Home screen and Profile — Yusuf (202305253)
//  What a button outside the Practice tab asks Practice (Hasan, Feature 4) to open.
//  ContentView keeps the latest request and switches to the Practice tab. Practice opens it
//  and sets it back to nil, so it is not opened again:
//
//      @Binding var request: PracticeRequest?
//
//      .onChange(of: request, initial: true) {
//          guard let request else { return }
//          // request.category, request.questionCount, request.startsNow
//          self.request = nil
//      }
//

import Foundation

/// Tells Practice which category to open.
struct PracticeRequest: Equatable {
    /// A new id each time, so tapping the same category twice opens it twice.
    let id = UUID()
    /// One of `QuizCategory.all`, e.g. "Science".
    let category: String
    /// nil = the normal length of a practice game.
    var questionCount: Int?
    /// true: start the quiz straight away. false: select the category and let the player choose the difficulty.
    var startsNow = false
    /// true: open the Daily Challenge screen.
    var isDaily = false

    /// A category chosen on Home, in Game Review or in My Mistakes.
    static func category(_ category: String) -> PracticeRequest {
        PracticeRequest(category: category)
    }

    /// "Play now" on the daily challenge card: today's category, 5 questions, starts straight away.
    /// Once the player has played today the button says "Practice more", which only selects the category.
    static func dailyChallenge(favourites: [String], hasPlayedToday: Bool, on date: Date = .now) -> PracticeRequest {
        let today = HomeViewModel.dailyCategory(favourites: favourites, on: date)
        guard !hasPlayedToday else { return .category(today) }
        return PracticeRequest(category: today, questionCount: HomeViewModel.dailyQuestionCount, startsNow: true, isDaily: true)
    }
}
