//
//  ProfileService.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  Reads and writes the profile data in Firestore (game results and notifications).
//  The ViewModels call this; the views never talk to Firestore directly.
//

import Foundation
import FirebaseFirestore

/// Every Firestore read and write for games and notifications.
struct ProfileService {
    private let users = Firestore.firestore().collection("users")

    private func results(_ uid: String) -> CollectionReference {
        users.document(uid).collection("results")
    }

    private func notifications(_ uid: String) -> CollectionReference {
        users.document(uid).collection("notifications")
    }

    // MARK: Results

    /// The user's games, newest first.
    func loadResults(for uid: String) async throws -> [GameResult] {
        let query = results(uid).order(by: "playedAt", descending: true)
        let snapshot = try await withTimeout(seconds: 10) { try await query.getDocuments() }
        return snapshot.documents.compactMap { try? $0.data(as: GameResult.self) }
    }

    /// The user's games, newest first. In debug builds, demo accounts (@polyquiz.test) get
    /// sample games the first time, so every screen can be shown in the demo.
    func loadResults(for user: User) async throws -> [GameResult] {
        let loaded = try await loadResults(for: user.id)
        #if DEBUG
        if loaded.isEmpty, user.email.hasSuffix("@polyquiz.test") {
            try await addSampleData(for: user.id)
            return try await loadResults(for: user.id)
        }
        #endif
        return loaded
    }

    // MARK: Public profile

    /// The summary other players may see, stored on the player's own users/{uid} document.
    func savePublicStats(_ stats: PublicStats, for uid: String) async throws {
        let encoded = try Firestore.Encoder().encode(stats)
        try await withTimeout(seconds: 10) {
            try await users.document(uid).setData(["publicStats": encoded], merge: true)
        }
    }

    /// Another player's public profile, or nil if there is no such player.
    func loadPublicPlayer(_ uid: String) async throws -> PublicPlayer? {
        let document = try await withTimeout(seconds: 10) { try await users.document(uid).getDocument() }
        guard document.exists else { return nil }
        let user = try document.data(as: User.self)
        let stats = (document.get("publicStats") as? [String: Any])
            .flatMap { try? Firestore.Decoder().decode(PublicStats.self, from: $0) }
        return PublicPlayer(user: user, stats: stats)
    }

    // MARK: Live updates

    /// The user's games, sent again every time one is added or changed in Firestore
    /// (for example when a Practice or Room game ends). The Firestore listener is removed
    /// as soon as the screen stops listening (the `for await` loop's task is cancelled).
    func resultsUpdates(for uid: String) -> AsyncThrowingStream<[GameResult], Error> {
        let query = results(uid).order(by: "playedAt", descending: true)
        return AsyncThrowingStream { continuation in
            let listener = query.addSnapshotListener { snapshot, error in
                if let error {
                    continuation.finish(throwing: error)
                } else if let snapshot {
                    continuation.yield(snapshot.documents.compactMap { try? $0.data(as: GameResult.self) })
                }
            }
            continuation.onTermination = { _ in listener.remove() }
        }
    }

    /// The user's notifications, live (newest first).
    func notificationsUpdates(for uid: String) -> AsyncThrowingStream<[AppNotification], Error> {
        let query = notifications(uid).order(by: "createdAt", descending: true)
        return AsyncThrowingStream { continuation in
            let listener = query.addSnapshotListener { snapshot, error in
                if let error {
                    continuation.finish(throwing: error)
                } else if let snapshot {
                    continuation.yield(snapshot.documents.compactMap { try? $0.data(as: AppNotification.self) })
                }
            }
            continuation.onTermination = { _ in listener.remove() }
        }
    }

    /// Writes one game. Other features use `session.saveGame(…)` (GameRecorder.swift) instead.
    func save(_ result: GameResult, for uid: String) async throws {
        let data = try Firestore.Encoder().encode(result)
        let document = results(uid).document(result.id)
        try await withTimeout(seconds: 10) { try await document.setData(data) }
    }

    // MARK: Notifications

    /// The user's notifications, newest first.
    func loadNotifications(for uid: String) async throws -> [AppNotification] {
        let query = notifications(uid).order(by: "createdAt", descending: true)
        let snapshot = try await withTimeout(seconds: 10) { try await query.getDocuments() }
        return snapshot.documents.compactMap { try? $0.data(as: AppNotification.self) }
    }

    func markRead(_ notificationID: String, for uid: String) async throws {
        let document = notifications(uid).document(notificationID)
        try await withTimeout(seconds: 10) { try await document.updateData(["isRead": true]) }
    }

    func deleteNotification(_ notificationID: String, for uid: String) async throws {
        let document = notifications(uid).document(notificationID)
        try await withTimeout(seconds: 10) { try await document.delete() }
    }

    /// Marks every unread notification as read in one batch.
    func markAllRead(_ notificationIDs: [String], for uid: String) async throws {
        guard !notificationIDs.isEmpty else { return }
        let batch = Firestore.firestore().batch()
        for id in notificationIDs {
            batch.updateData(["isRead": true], forDocument: notifications(uid).document(id))
        }
        try await withTimeout(seconds: 10) { try await batch.commit() }
    }

    // MARK: Delete account

    /// Deletes the user's results, notifications and profile document.
    /// (Firestore doesn't delete sub-collections with their parent, so each one is emptied first.)
    func deleteAllData(for uid: String) async throws {
        let batch = Firestore.firestore().batch()
        for collection in [results(uid), notifications(uid)] {
            let snapshot = try await withTimeout(seconds: 10) { try await collection.getDocuments() }
            snapshot.documents.forEach { batch.deleteDocument($0.reference) }
        }
        batch.deleteDocument(users.document(uid))
        try await withTimeout(seconds: 10) { try await batch.commit() }
    }

    // MARK: Test data

    #if DEBUG
    /// Fills a demo account with sample games and notifications so every Profile screen
    /// has something to show in the demo. Debug builds only.
    func addSampleData(for uid: String) async throws {
        let batch = Firestore.firestore().batch()
        for result in SampleData.results() {
            batch.setData(try Firestore.Encoder().encode(result), forDocument: results(uid).document(result.id))
        }
        for notification in SampleData.notifications() {
            batch.setData(try Firestore.Encoder().encode(notification),
                          forDocument: notifications(uid).document(notification.id))
        }
        try await withTimeout(seconds: 10) { try await batch.commit() }
    }
    #endif
}

#if DEBUG
/// Sample data for demo accounts and Xcode previews.
enum SampleData {
    private static func daysAgo(_ days: Double, hour: Double = 0) -> Date {
        .now.addingTimeInterval(-(days * 86_400 + hour * 3_600))
    }

    /// Example games for test accounts.
    static func results() -> [GameResult] {
        [
            GameResult(category: "Bahrain", difficulty: "Hard", score: 8, total: 10, place: 1,
                       playedAt: daysAgo(0, hour: 2), answers: [
                        AnsweredQuestion(question: "What is the capital of Bahrain?",
                                         yourAnswer: "Muharraq", correctAnswer: "Manama"),
                        AnsweredQuestion(question: "Which ancient civilization was centred in Bahrain?",
                                         yourAnswer: "Dilmun", correctAnswer: "Dilmun"),
                        AnsweredQuestion(question: "What is Bahrain's national currency?",
                                         yourAnswer: "Bahraini Dinar", correctAnswer: "Bahraini Dinar"),
                       ]),
            GameResult(category: "Bahrain", difficulty: "Medium", score: 7, total: 10, place: 2,
                       playedAt: daysAgo(1), answers: [
                        AnsweredQuestion(question: "Which island is the largest in Bahrain?",
                                         yourAnswer: "Bahrain Island", correctAnswer: "Bahrain Island"),
                        AnsweredQuestion(question: "When is Bahrain's National Day?",
                                         yourAnswer: "16 December", correctAnswer: "16 December"),
                       ]),
            GameResult(category: "Science", difficulty: "Easy", score: 6, total: 10, place: 3,
                       playedAt: daysAgo(2), answers: [
                        AnsweredQuestion(question: "What gas do plants take in?",
                                         yourAnswer: "Oxygen", correctAnswer: "Carbon dioxide"),
                        AnsweredQuestion(question: "How many planets are in the Solar System?",
                                         yourAnswer: "8", correctAnswer: "8"),
                       ]),
            GameResult(category: "General Knowledge", difficulty: "Medium", score: 7, total: 10, place: 1,
                       playedAt: daysAgo(3)),
            GameResult(category: "General Knowledge", difficulty: "Medium", score: 9, total: 10, place: 1,
                       playedAt: daysAgo(4)),
            GameResult(category: "Science", difficulty: "Medium", score: 5, total: 10, place: nil,
                       playedAt: daysAgo(5)),
            GameResult(category: "Bahrain", difficulty: "Easy", score: 8, total: 10, place: 2,
                       playedAt: daysAgo(6)),
            GameResult(category: "General Knowledge", difficulty: "Hard", score: 6, total: 10, place: 4,
                       playedAt: daysAgo(12)),
            GameResult(category: "General Knowledge", difficulty: "Easy", score: 8, total: 10, place: 1,
                       playedAt: daysAgo(20)),
            GameResult(category: "Science", difficulty: "Hard", score: 5, total: 10, place: 2,
                       playedAt: daysAgo(45)),
        ]
    }

    /// Example notifications for test accounts.
    static func notifications() -> [AppNotification] {
        [
            AppNotification(kind: .quizRejected, title: "Quiz rejected",
                            message: "Math Basics was rejected: Question 4 has two correct answers.",
                            createdAt: daysAgo(0, hour: 2)),
            AppNotification(kind: .quizApproved, title: "Quiz approved",
                            message: "Bahrain History is now live for players.", createdAt: daysAgo(1)),
            AppNotification(kind: .badge, title: "Badge unlocked",
                            message: "10 Wins – win 10 games.", createdAt: daysAgo(1, hour: 3)),
            AppNotification(kind: .friendRequest, title: "Friend request",
                            message: "Noor wants to be your friend.", createdAt: daysAgo(2), isRead: true),
            AppNotification(kind: .tournament, title: "Tournament starts soon",
                            message: "Campus Quiz Cup starts in 1 hour.", createdAt: daysAgo(3), isRead: true),
            AppNotification(kind: .weekly, title: "Weekly reset",
                            message: "You finished #3 this week. +150 XP.", createdAt: daysAgo(6), isRead: true),
        ]
    }
}
#endif
