//
//  RoomTests.swift
//  PolyQuizTests
//
//  Rooms (Feature 3): typed numbers, lost connections and the question order.
//

import Foundation
import Testing
@testable import PolyQuiz

@MainActor
struct RoomTests {

    @Test func typedNumbersAreRead() {
        #expect(GameStepperRow.number(from: "12") == 12)
        #expect(GameStepperRow.number(from: "١٢") == 12)
        #expect(GameStepperRow.number(from: "") == nil)
        #expect(GameStepperRow.number(from: "1a") == nil)
    }

    @Test func typedNumbersStayInRange() {
        #expect(GameStepperRow.clamp(20, to: 2...8) == 8)
        #expect(GameStepperRow.clamp(1, to: 2...8) == 2)
        #expect(GameStepperRow.clamp(5, to: 2...8) == 5)
    }

    @Test func silentPlayerIsLost() {
        let start = Date(timeIntervalSince1970: 1_000)
        var tracker = ConnectionTracker()
        var ali = RoomPlayer(id: "ali", name: "Ali", heartbeat: 1)
        let noor = RoomPlayer(id: "noor", name: "Noor", heartbeat: 1)
        tracker.update([ali, noor], now: start)

        ali.heartbeat = 2
        tracker.update([ali, noor], now: start.addingTimeInterval(20))

        #expect(tracker.lostPlayers(in: [ali, noor], now: start.addingTimeInterval(24)).isEmpty)
        #expect(tracker.lostPlayers(in: [ali, noor], now: start.addingTimeInterval(30)).map(\.id) == ["noor"])
    }

    @Test func restartGivesEveryoneMoreTime() {
        let start = Date(timeIntervalSince1970: 1_000)
        let ali = RoomPlayer(id: "ali", name: "Ali", heartbeat: 1)
        var tracker = ConnectionTracker()
        tracker.update([ali], now: start)
        tracker.restart(now: start.addingTimeInterval(60))
        #expect(tracker.lostPlayers(in: [ali], now: start.addingTimeInterval(70)).isEmpty)
    }

    @Test func sameRoomCodeGivesSameQuestions() {
        let first = QuestionBank.questions(category: .science, difficulty: .medium, count: 5, seed: "K7Q2")
        let second = QuestionBank.questions(category: .science, difficulty: .medium, count: 5, seed: "K7Q2")
        #expect(first.map(\.text) == second.map(\.text))
        #expect(first.count == 5)
    }

    @Test func playAgainAfterTheHostLeftGoesHome() {
        let flow = RoomsFlowViewModel()
        let lobby = LobbyViewModel(room: Room.sampleToJoin)
        lobby.roomClosed = true
        flow.lobby = lobby
        flow.path = [.lobby, .game]

        flow.playAgain()

        #expect(flow.path.isEmpty)
        #expect(flow.errorTitle == "Room closed")
        #expect(flow.errorMessage != nil)
    }

    @Test func playersWithTheSameNameAreNotMixedUp() {
        let me = RoomPlayer(id: "me", name: "Ali", score: 100)
        let other = RoomPlayer(id: "other", name: "Ali", score: 300)
        var room = Room.sampleToJoin
        room.players = [other, me]
        let lobby = LobbyViewModel(room: room, myName: "Ali", myID: "me")
        #expect(lobby.isMe(me))
        #expect(!lobby.isMe(other))
        #expect(lobby.me?.score == 100)
    }

    @Test func aTournamentPlayerIsFoundByIDNotByName() {
        var tournament = Tournament.hostedSamples[0]
        tournament.status = .live
        tournament.playedRounds = 0
        tournament.players = [TournamentPlayer(id: "other", name: "Ali", roundScores: [500])]
        let model = TournamentsViewModel(tournaments: [tournament], myName: "Ali")
        model.myID = "me"
        #expect(!model.isJoined(tournament))

        tournament.players.append(TournamentPlayer(id: "me", name: "Ali"))
        #expect(model.isJoined(tournament))
        #expect(!model.hasPlayedCurrentRound(tournament))       // only the other Ali has played
    }
}
