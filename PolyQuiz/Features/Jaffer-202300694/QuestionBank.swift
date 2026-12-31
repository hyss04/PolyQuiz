//
//  QuestionBank.swift
//  PolyQuiz
//
//  Feature 3 + 9: Rooms and Tournaments — Jaffar (202300694)
//
//  1. Approved quizzes from Firestore (`quizzes`, status "Approved"), written by the
//     Quiz Creator (F7) / AI Generator (F8) and approved by the Admin (F10). Players choose
//     one in Practice, Create Room or a tournament round (`quizzes`).
//  2. Ready-made quizzes (StarterQuizzes.swift), always there.
//  3. Mixed questions: the shared list Practice uses too (Core/Services/Questions), 60 per category.
//     The room's difficulty decides how many are easy, medium and hard.
//
//  Every phone in a room must play the same questions in the same order, so the host's
//  questions are saved with the room. Tournament rounds without a chosen quiz are shuffled
//  with a seed made from the tournament code (same code = same questions).
//

import Foundation
import FirebaseFirestore

/// An approved quiz that can be chosen for a game.
struct PlayableQuiz: Identifiable, Hashable {
    let id: String
    let title: String
    let creatorName: String
    /// "" for the ready-made quizzes in StarterQuizzes.swift.
    let creatorID: String
    let isAIGenerated: Bool
    let category: QuizCategory
    let difficulty: QuestionDifficulty
    let secondsPerQuestion: Int
    let questions: [QuizQuestion]

    init(id: String, title: String, creatorName: String, creatorID: String = "", isAIGenerated: Bool = false,
         category: QuizCategory, difficulty: QuestionDifficulty, secondsPerQuestion: Int, questions: [QuizQuestion]) {
        self.id = id
        self.title = title
        self.creatorName = creatorName
        self.creatorID = creatorID
        self.isAIGenerated = isAIGenerated
        self.category = category
        self.difficulty = difficulty
        self.secondsPerQuestion = secondsPerQuestion
        self.questions = questions
    }

    /// nil when the quiz has no question that can be played.
    /// Flagged and broken questions are left out. One option = "Type answer".
    init?(_ quiz: SubmittedQuiz) {
        let category = QuizCategory(rawValue: quiz.category) ?? .generalKnowledge
        let difficulty = QuestionDifficulty(rawValue: quiz.difficulty) ?? .medium
        let questions = quiz.questions.compactMap { question -> QuizQuestion? in
            let options = Array(question.options.prefix(4))
            guard !question.isFlagged, !question.text.isEmpty, options.indices.contains(question.correctIndex) else { return nil }
            return QuizQuestion(id: question.id, prompt: question.text, options: options,
                                correctIndex: question.correctIndex, difficulty: difficulty,
                                timeLimitSeconds: quiz.secondsPerQuestion, explanation: question.explanation,
                                category: category, imageData: question.imageData)
        }
        guard !questions.isEmpty else { return nil }
        self.init(id: quiz.id, title: quiz.title, creatorName: quiz.creatorName, creatorID: quiz.creatorID,
                  isAIGenerated: quiz.isAIGenerated, category: category, difficulty: difficulty,
                  secondsPerQuestion: quiz.secondsPerQuestion, questions: questions)
    }

    /// Search by name, category or creator.
    func matches(_ search: String) -> Bool {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty
            || [title, category.rawValue, creatorName].contains { $0.localizedCaseInsensitiveContains(query) }
    }

    /// Ready-made quizzes can't be reported: they are part of the app.
    var isReadyMade: Bool { creatorID.isEmpty }

    /// "Bahrain · Medium · 10 questions"
    var details: String {
        let count = questions.count == 1 ? "1 question" : "\(questions.count) questions"
        return "\(category.rawValue) · \(difficulty.rawValue) · \(count)"
    }

    var roomCategory: Room.Category { Room.Category(rawValue: category.rawValue) ?? .general }
    var roomDifficulty: Room.Difficulty { Room.Difficulty(rawValue: difficulty.rawValue) ?? .medium }

    var gameQuestions: [GameQuestion] {
        questions.map(\.gameQuestion)
    }
}

/// Gives rooms and tournaments their questions, and holds the quizzes that can be chosen.
enum QuestionBank {
    /// The approved quizzes from Firestore, newest first. Empty until `refresh()` finds some.
    private(set) static var created: [PlayableQuiz] = []
    /// Everything a player can choose: created quizzes first, then the ready-made ones.
    static var quizzes: [PlayableQuiz] { created + StarterQuizzes.all }

    /// Loads the approved quizzes. Called when Practice, Rooms and the quiz lists open.
    /// No connection or no permission → the quizzes already loaded stay.
    static func refresh() async {
        guard GameFirebase.isAvailable else { return }
        do {
            _ = try await GameFirebase.shared.signIn()
            await QuestionEdits.refresh()          // questions an admin edited or removed
            let snapshot = try await Firestore.firestore().collection("quizzes")
                .whereField("status", isEqualTo: QuizReviewStatus.approved.rawValue)
                .getDocuments()

            created = snapshot.documents
                .compactMap { CreatorQuizStore.quiz(from: $0) }
                .sorted { $0.submittedAt > $1.submittedAt }
                .compactMap(PlayableQuiz.init)
        } catch {
            print("Approved quizzes could not be loaded: \(error)")
        }
    }

    /// The pictures of a quiz, by question id. They are not saved with the room, because the room
    /// is sent to every phone each time a player answers and must stay small.
    static func pictures(quizID: String) async -> [String: Data] {
        if let quiz = created.first(where: { $0.id == quizID }) { return pictures(in: quiz) }
        guard GameFirebase.isAvailable,
              let document = try? await Firestore.firestore().collection("quizzes").document(quizID).getDocument(),
              let quiz = CreatorQuizStore.quiz(from: document).flatMap(PlayableQuiz.init) else { return [:] }
        return pictures(in: quiz)
    }

    static func pictures(in quiz: PlayableQuiz) -> [String: Data] {
        Dictionary(quiz.questions.compactMap { question in question.imageData.map { (question.id, $0) } },
                   uniquingKeysWith: { first, _ in first })
    }

    /// Mixed questions for one game. `seed` = room code (or tournament code + round),
    /// so every phone gets the same list.
    static func questions(category: Room.Category, difficulty: Room.Difficulty,
                          count: Int, seed: String) -> [GameQuestion] {
        var generator = SeededGenerator(seed: seed)
        return SharedQuestionBank.pick(category.shared, difficulty.shared, count: max(1, count), using: &generator)
            .map(\.gameQuestion)
    }

    /// How many questions a category has (the Questions stepper never goes past this).
    static func count(for category: Room.Category) -> Int {
        SharedQuestionBank.questions(in: category.shared).count
    }
}

extension Room.Category {
    var shared: QuizCategory { QuizCategory(rawValue: rawValue) ?? .generalKnowledge }
}

extension Room.Difficulty {
    var shared: QuestionDifficulty { QuestionDifficulty(rawValue: rawValue) ?? .medium }
}

extension QuizQuestion {
    var gameQuestion: GameQuestion {
        GameQuestion(id: id, text: prompt, options: options, correctIndex: correctIndex,
                     hasPicture: imageData != nil)
    }
}

/// Same seed → same random numbers on every phone (SplitMix64).
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: String) {
        // FNV-1a hash of the text (Swift's hashValue changes every launch, so it can't be used)
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        state = hash
    }

    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
}
