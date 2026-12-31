//
//  SharedQuestionBankTests.swift
//  PolyQuizTests
//
//  The questions shared by Practice and Rooms, the easy / medium / hard mix, bans and Profile badges.
//

import Foundation
import Testing
@testable import PolyQuiz

struct SharedQuestionBankTests {
    @Test("Six categories, each with 20 easy, 20 medium and 20 hard questions")
    func sizes() {
        #expect(QuizCategory.all == ["General Knowledge", "Bahrain", "Science", "Math", "History", "Sports"])
        #expect(Room.Category.allCases.map(\.rawValue) == QuizCategory.all)
        #expect(CreatorCategory.allCases.map(\.rawValue) == QuizCategory.all)
        #expect(QuizCategoryOption.allCases.map(\.rawValue) == QuizCategory.all)
        for category in QuizCategory.allCases {
            for level in QuestionDifficulty.allCases {
                let questions = SharedQuestionBank.questions(in: category).filter { $0.difficulty == level }
                #expect(questions.count == 20, "\(category.rawValue) \(level.rawValue)")
            }
        }
    }

    @Test("Every question has 4 different options, a correct one and an explanation, and none is repeated")
    func quality() {
        let all = SharedQuestionBank.all
        for question in all {
            #expect(Set(question.options.map { $0.lowercased() }).count == 4, "\(question.prompt)")
            #expect(question.options.indices.contains(question.correctIndex))
            #expect(question.explanation?.isEmpty == false)
            #expect(question.prompt.hasSuffix("?"), "\(question.prompt)")
        }
        #expect(Set(all.map(\.id)).count == 360)
        #expect(Set(all.map { $0.prompt.lowercased() }).count == 360)
        // the correct answer is not always the same letter
        for index in 0..<4 { #expect(all.filter { $0.correctIndex == index }.count > 50) }
    }

    @Test("The mix for 10 questions is the one the group chose")
    func mixOfTen() {
        #expect(QuestionMix(.easy, count: 10).text == "7 easy · 2 medium · 1 hard")
        #expect(QuestionMix(.medium, count: 10).text == "3 easy · 5 medium · 2 hard")
        #expect(QuestionMix(.hard, count: 10).text == "1 easy · 3 medium · 6 hard")
    }

    @Test("Every length adds up, and a harder level never gets easier")
    func mixOfAnyLength() {
        for count in 0...20 {
            let mixes = QuestionDifficulty.allCases.map { QuestionMix($0, count: count) }
            for mix in mixes { #expect(mix.easy + mix.medium + mix.hard == count) }
            #expect(mixes[0].easy >= mixes[1].easy && mixes[1].easy >= mixes[2].easy, "\(count)")
            #expect(mixes[0].hard <= mixes[1].hard && mixes[1].hard <= mixes[2].hard, "\(count)")
        }
        #expect(QuestionMix(.hard, count: 5).text == "2 medium · 3 hard")
    }

    @Test("Practice and Rooms use the same questions, mixed the same way", arguments: QuestionDifficulty.allCases)
    func sameBank(level: QuestionDifficulty) async throws {
        let ids = Dictionary(uniqueKeysWithValues: SharedQuestionBank.all.map { ($0.id, $0) })
        let mix = QuestionMix(level, count: 10)
        for category in QuizCategory.allCases {
            let practice = try await SharedQuestionProvider().questions(category: category, difficulty: level, count: 10)
            let room = QuestionBank.questions(category: try #require(Room.Category(rawValue: category.rawValue)),
                                              difficulty: try #require(Room.Difficulty(rawValue: level.rawValue)),
                                              count: 10, seed: "K7Q2")
            for chosen in [practice.map(\.id), room.map(\.id)] {
                let questions = chosen.compactMap { ids[$0] }
                #expect(Set(chosen).count == 10 && questions.count == 10)
                #expect(questions.allSatisfy { $0.category == category })
                for each in QuestionDifficulty.allCases {
                    #expect(questions.filter { $0.difficulty == each }.count == mix.count(each))
                }
            }
        }
    }

    @Test("The Daily Challenge is the same on every phone and changes the next day")
    func daily() {
        let day = Date(timeIntervalSince1970: 1_798_700_000)
        let today = DailyQuestionSet.questions(for: day).map(\.id)
        #expect(today.count == 5 && today == DailyQuestionSet.questions(for: day).map(\.id))
        #expect(today != DailyQuestionSet.questions(for: day.addingTimeInterval(86_400)).map(\.id))
    }

    // MARK: Old data

    @Test("Progress and favourites saved with a removed category still open")
    func removedCategories() throws {
        let old = Data(#"["Memory","Easy","Science","Hard"]"#.utf8)
        let levels = try JSONDecoder().decode([QuizCategory: QuestionDifficulty].self, from: old)
        #expect(levels[.science] == .hard)

        let user = TestData.user(name: "Yusuf", favourites: ["Memory", "Science"])
        #expect(user.currentFavourites == ["Science"])
        #expect(HomeViewModel.dailyCategory(favourites: ["Memory", "Science"]) == "Science")
        #expect(QuizCategory.all.contains(HomeViewModel.dailyCategory(favourites: ["Memory"])))
    }

    // MARK: Bans

    @Test("A banned account is recognised, and accounts without the field are not banned")
    func bans() throws {
        var user = TestData.user(name: "Ali", favourites: [])
        #expect(!user.isBanned)
        user.isSuspended = true
        #expect(user.isBanned)
        #expect(try JSONDecoder().decode(User.self, from: JSONEncoder().encode(user)).isBanned)
        user.isSuspended = false
        #expect(!user.isBanned)
    }

    @Test("Admins can search accounts by name or email")
    func accountSearch() {
        let users = [TestData.user(name: "Ali", favourites: []), TestData.user(name: "Sara", favourites: [])]
        #expect(AdminAccountsModel.users(users, matching: "  ").count == 2)
        #expect(AdminAccountsModel.users(users, matching: " sar ").map(\.name) == ["Sara"])
        #expect(AdminAccountsModel.users(users, matching: "nobody").isEmpty)
        #expect(AdminAccountsModel.named(TestData.user(name: "")).name == "Player test")
        #expect(AdminAccountsModel.named(users[0]).name == "Ali")
    }

    // MARK: Badges on the Profile

    @Test("Pinned badges come first, then unlocked ones, then the closest locked ones")
    func profileBadges() {
        func badge(_ id: String, _ progress: Int) -> Badge {
            Badge(id: id, title: id, summary: "", progress: progress, goal: 10)
        }
        let badges = [badge("far", 1), badge("done", 10), badge("close", 8), badge("pinned", 10)]
        #expect(badges.forProfile(pinned: ["pinned", "far"]).map(\.id) == ["pinned", "done", "close", "far"])
        #expect(badges.forProfile(pinned: [], count: 1).map(\.id) == ["done"])
    }
}
