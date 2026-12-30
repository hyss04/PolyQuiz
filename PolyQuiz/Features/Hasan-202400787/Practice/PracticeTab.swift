//
//  PracticeTab.swift
//  PolyQuiz
//
//  The Practice tab: categories -> quiz -> result, plus the way into
//  Daily Challenge, Level & XP and Badges.
//

import SwiftUI

struct PracticeTab: View {
    /// Set by Home and Profile buttons (see PracticeRequest.swift).
    @Binding var request: PracticeRequest?

    @Environment(AppSessionStore.self) private var session
    @Environment(SessionStore.self) private var account
    @State private var path: [PracticeRoute] = []
    @State private var requestedCategory: QuizCategory?
    @State private var requestID: UUID?
    /// Set only for a quiz started straight from a request.
    @State private var requestedCount: Int?

    var body: some View {
        NavigationStack(path: $path) {
            PracticeView(
                requestedCategory: requestedCategory,
                requestID: requestID,
                initialDifficulty: { session.practiceLevel(for: $0) },
                onStart: { category, difficulty, timed in
                    requestedCount = nil
                    path = [.session(category: category, difficulty: difficulty, timed: timed)]
                }
            )
            .pqNavigationBar("Practice")
            .toolbar {
                Menu("More", systemImage: "ellipsis.circle") {
                    Button("Daily Challenge") { path.append(.daily) }
                    Button("Level & XP") { path.append(.levelXP) }
                    Button("Badges") { path.append(.badges) }
                }
            }
            .navigationDestination(for: PracticeRoute.self) { route in
                switch route {
                case .daily: DailyChallengeScreen()
                case .levelXP: LevelXPScreen()
                case .badges: BadgesScreen()
                case .session(let category, let difficulty, let timed):
                    PracticeSessionScreen(
                        category: category,
                        difficulty: difficulty,
                        timed: timed,
                        count: requestedCount ?? 10
                    ) { result in
                        session.recordPractice(result)
                        account.save(result)
                        // Replace the whole stack so Back from the result goes to the categories.
                        path = [.result(result)]
                    }

                case .result(let result):
                    PracticeResultView(
                        result: result,
                        onNextLevel: {
                            requestedCount = nil
                            path = [.session(
                                category: result.category,
                                difficulty: result.nextDifficulty,
                                timed: result.timed
                            )]
                        },
                        onBack: { path = [] }
                    )
                }
            }
        }
        .onChange(of: session.badgeAction, initial: true) {
            guard let action = session.badgeAction else { return }
            if action == .dailyChallenge { path = [.daily] }
            if action == .practice { path = [] }
            session.badgeAction = nil
        }
        .onChange(of: request, initial: true) {
            guard let request else { return }
            self.request = nil
            if request.isDaily {
                path = [.daily]
                return
            }
            guard let category = QuizCategory(rawValue: request.category) else { return }
            requestedCategory = category
            requestID = request.id
            requestedCount = request.questionCount
            path = request.startsNow
                ? [.session(category: category, difficulty: session.practiceLevel(for: category), timed: false)]
                : []
        }
    }
}

extension SessionStore {
    /// Adds a finished practice game to the player's history (Profile, streak, mistakes).
    func save(_ result: PracticeResult) {
        saveGame(
            category: result.category.rawValue,
            difficulty: result.difficulty.rawValue,
            answers: result.answers.map {
                AnsweredQuestion(question: $0.prompt, selected: $0.selectedAnswer, correct: $0.correctAnswer)
            }
        )
    }
}
