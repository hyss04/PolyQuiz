//
//  TestData.swift
//  PolyQuizTests — Yusuf (202305253)
//  Small helpers to build test games and users.
//

import Foundation
@testable import PolyQuiz

enum TestData {
    static func game(_ category: String = "Science", score: Int, total: Int = 10,
                     place: Int? = nil, daysAgo: Int = 0) -> GameResult {
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now)!
        return GameResult(category: category, difficulty: "Medium", score: score, total: total,
                          place: place, playedAt: date)
    }

    static func user(name: String = "Yusuf Test", favourites: [String] = [], photo: String? = nil) -> User {
        User(id: "test-uid", name: name, email: "test@polyquiz.test", PFP: photo,
             userRole: .Player, status: .approved, favouriteCategories: favourites)
    }

    nonisolated static func day(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.calendar = Calendar(identifier: .gregorian)
        return formatter.date(from: text)!
    }
}

/// Stands in for Cloudinary so tests never touch the network.
struct FakeUploader: PhotoUploading {
    var result: Result<URL, Error> = .success(URL(string: "https://res.cloudinary.com/demo/image/upload/v1/a.jpg")!)
    func upload(jpeg: Data, for uid: String) async throws -> URL { try result.get() }
}
