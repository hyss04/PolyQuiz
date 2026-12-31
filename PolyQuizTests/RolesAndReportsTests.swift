//
//  RolesAndReportsTests.swift
//  PolyQuizTests
//  The role ladder and its requests, tournament approval, plays of created quizzes,
//  reports and the ready-made quizzes.
//

import Foundation
import Testing
@testable import PolyQuiz

@MainActor
@Suite("Roles, reports and quiz stats")
struct RolesAndReportsTests {
    private func user(_ id: String, _ role: UserRole, wants: UserRole? = nil,
                      status: AccountStatus = .approved) -> User {
        var user = User(id: id, name: id, email: "\(id)@polyquiz.test", userRole: role, status: status)
        user.requestedRole = wants
        return user
    }

    private func result(_ quizID: String?, score: Int, total: Int = 10) -> GameResult {
        GameResult(category: "Science", difficulty: "Easy", score: score, total: total, quizID: quizID)
    }

    // MARK: Roles

    @Test("Player → Creator → Host → Admin: each role adds to the one before")
    func ladder() {
        #expect(UserRole.allCases.sorted() == [.Player, .QuizCreator, .ChallengeHost, .Admin])
        #expect(UserRole.allCases.filter(\.canCreateQuizzes) == [.QuizCreator, .ChallengeHost, .Admin])
        #expect(UserRole.allCases.filter(\.canHostTournaments) == [.ChallengeHost, .Admin])
        #expect(UserRole.Player.requestable == [.QuizCreator, .ChallengeHost])
        #expect(UserRole.QuizCreator.requestable == [.ChallengeHost])
        #expect(UserRole.ChallengeHost.requestable.isEmpty)      // nobody can ask to be an Admin
    }

    @Test("Only real requests for a bigger role reach the admin")
    func roleRequests() {
        let users = [user("wants", .Player, wants: .QuizCreator), user("nothing", .Player),
                     user("smaller", .ChallengeHost, wants: .QuizCreator),
                     user("new", .QuizCreator, wants: .ChallengeHost, status: .pending)]
        #expect(AdminAccountsModel.roleRequests(in: users).map(\.id) == ["wants"])
    }

    @Test("A profile saved before role requests existed still opens")
    func oldProfile() throws {
        let data = try JSONEncoder().encode(user("old", .Player))
        #expect(try JSONDecoder().decode(User.self, from: data).requestedRole == nil)
    }

    // MARK: Tournaments

    @Test("A host's tournament waits for the admin, an admin's own one doesn't")
    func tournamentApproval() {
        for isAdmin in [false, true] {
            let model = TournamentsViewModel(tournaments: [])
            model.isAdmin = isAdmin
            model.create(Tournament.hostedSamples[0])
            #expect(model.tournaments.first?.approval == (isAdmin ? .approved : .pending))
        }
    }

    @Test("Editing a rejected tournament asks the admin again")
    func rejectedTournament() {
        var tournament = Tournament.hostedSamples[0]
        tournament.approval = .rejected
        tournament.rejectionReason = "No date"
        #expect(tournament.statusText == "Rejected")
        let model = TournamentsViewModel(tournaments: [tournament])
        model.save(tournament)
        #expect(model.tournaments.first?.approval == .pending)
        #expect(model.tournaments.first?.rejectionReason == "")
        #expect(model.tournaments.first?.statusText == "Waiting for approval")
    }

    @Test("Home shows a live or the next approved tournament, never one that waits for approval")
    func homeTournament() {
        func tournament(_ name: String, _ status: Tournament.Status, days: Double,
                        _ approval: Tournament.Approval = .approved) -> Tournament {
            var item = Tournament.hostedSamples[0]
            item.name = name
            item.status = status
            item.date = .now.addingTimeInterval(days * 86_400)
            item.approval = approval
            return item
        }
        var list = [tournament("Later", .upcoming, days: 5), tournament("Waiting", .upcoming, days: 1, .pending),
                    tournament("Next", .upcoming, days: 2), tournament("Missed", .upcoming, days: -1)]
        #expect(TournamentsCard.featured(in: list)?.name == "Next")
        list.append(tournament("Now", .live, days: 0))
        #expect(TournamentsCard.featured(in: list)?.name == "Now")
        #expect(TournamentsCard.featured(in: [])  == nil)
    }

    // MARK: Quiz stats

    @Test("Each game of a created quiz counts once; mixed games don't count")
    func summary() {
        let summary = QuizPlaySync.summary(of: [result("a", score: 8), result("a", score: 6),
                                                result(nil, score: 10), result("b", score: 1, total: 4)])
        #expect(summary == ["a": QuizPlays(plays: 2, correct: 14, questions: 20),
                            "b": QuizPlays(plays: 1, correct: 1, questions: 4)])
        #expect(summary["a"]?.text == "2 plays · 70% avg score")
    }

    @Test("The creator sees all players together, only for their own quizzes")
    func combine() {
        let players = [["a": QuizPlays(plays: 2, correct: 14, questions: 20), "other": QuizPlays(plays: 9)],
                       ["a": QuizPlays(plays: 1, correct: 10, questions: 10)]]
        let stats = QuizStatsModel.combine(players, quizIDs: ["a", "never"])
        #expect(stats == ["a": QuizPlays(plays: 3, correct: 24, questions: 30)])
        #expect(stats["a"]?.averageText == "80%")
        #expect(QuizPlays().text == "No plays yet")
        #expect(QuizPlays().averageText == "–")
    }

    @Test("A chosen quiz keeps its id in the room, so the game counts for it")
    func quizID() throws {
        let quiz = try #require(PlayableQuiz(SubmittedQuiz.sample(.approved)))
        #expect(TournamentQuiz(quiz).quizID == quiz.id)
        #expect(GameResult(category: "Science", difficulty: "Easy", answers: [], quizID: quiz.id).quizID == quiz.id)
    }

    // MARK: Reports

    @Test("Players, quizzes and questions can be reported, each with its own reasons")
    func reports() {
        #expect(ReportType(rawValue: "quiz") == .quiz)
        for type in [ReportType.question, .quiz, .user] { #expect(type.reasons.count >= 3) }
        let reports = ["Offensive", "Wrong answers", "Wrong answers"].enumerated().map {
            PlayerReport(id: "\($0.offset)", targetID: "q", title: "Quiz", reason: $0.element,
                         isOpen: true, resolution: "", createdAt: .now)
        }
        let group = ReportGroup(targetID: "q", title: "Quiz", reports: reports)
        #expect(group.mainReason == "Wrong answers")
        #expect(group.timesText == "3 times")
    }

    // MARK: Ready-made quizzes

    @Test("18 ready-made quizzes: 3 per category, every question can be played")
    func starterQuizzes() {
        #expect(StarterQuizzes.all.count == 18)
        for category in QuizCategory.allCases {
            #expect(StarterQuizzes.all.filter { $0.category == category }.count == 3)
        }
        for quiz in StarterQuizzes.all {
            #expect(quiz.isReadyMade && !quiz.isAIGenerated)
            #expect(quiz.questions.count == 8)
            for question in quiz.questions {
                #expect(question.options.count == 4)
                #expect(Set(question.options.map { $0.lowercased() }).count == 4, "\(question.prompt)")
                #expect(question.options.indices.contains(question.correctIndex))
                #expect(question.explanation?.isEmpty == false)
            }
        }
        let prompts = StarterQuizzes.all.flatMap(\.questions).map { $0.prompt.lowercased() }
        #expect(Set(prompts).count == prompts.count)
        // not always the same letter
        #expect(Set(StarterQuizzes.all.flatMap(\.questions).map(\.correctIndex)) == [0, 1, 2, 3])
    }

    @Test("Create Room can show only the quizzes made with AI")
    func chooser() {
        let ai = PlayableQuiz(id: "1", title: "Pearls", creatorName: "Sara", creatorID: "u1", isAIGenerated: true,
                              category: .bahrain, difficulty: .easy, secondsPerQuestion: 15, questions: [])
        let hand = PlayableQuiz(id: "2", title: "Ships", creatorName: "Ali", creatorID: "u2",
                                category: .bahrain, difficulty: .easy, secondsPerQuestion: 15, questions: [])
        let all = [ai, hand, StarterQuizzes.all[0]]
        #expect(all.filter { QuizChooser.Filter.ai.matches($0) } == [ai])
        #expect(all.filter { QuizChooser.Filter.creators.matches($0) } == [hand])
        #expect(all.filter { QuizChooser.Filter.readyMade.matches($0) } == [StarterQuizzes.all[0]])
        #expect(ai.matches(" sara ") && !hand.matches("sara"))
    }
}
