//
//  GameFirebase.swift
//  PolyQuiz
//
//  Feature 3 Rooms + Feature 9 Tournaments (Jaffar Abdulrasool - 202300694)
//
//  Firestore layout:
//    rooms/{CODE}          code, hostName, category, difficulty, maxPlayers, questionCount,
//                          isPrivate, status, currentQuestion, quizTitle, secondsPerQuestion,
//                          questions: [ { id, text, options, correctIndex, hasPicture } ],
//                          players: { uid: { name, isHost, isReady, score, answered, finished,
//                                            heartbeat, joinedAt } }
//    tournaments/{id}      name, code, hostID, hostName, date, category, maxPlayers, prize,
//                          status, approval ("Pending" / "Approved" / "Rejected"), rejectionReason,
//                          playedRounds, rounds: [ { id, quizTitle, questionCount,
//                          and for a created quiz: category, secondsPerQuestion, questions } ],
//                          players: { uid: { name, roundScores, joinedAt } }
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

/// The person playing on this phone.
struct GamePlayerID: Equatable {
    var uid: String
    var name: String
}

/// What can go wrong, in words the player understands.
enum GameFirebaseError: LocalizedError {
    case roomNotFound, roomFull, roomStarted
    case tournamentNotFound, tournamentFull, tournamentClosed

    /// The text shown in the app.
    var errorDescription: String? {
        switch self {
        case .roomNotFound:       "Room not found. Check the code and try again."
        case .roomFull:           "This room is full."
        case .roomStarted:        "This game has already started."
        case .tournamentNotFound: "Tournament not found."
        case .tournamentFull:     "This tournament is full."
        case .tournamentClosed:   "Joining is closed for this tournament."
        }
    }
}

/// One place for all my Firestore work, so the views and view models stay simple.
final class GameFirebase {
    static let shared = GameFirebase()

    /// False in Xcode previews (Firebase is not set up there), so previews keep using sample data.
    static var isAvailable: Bool { FirebaseApp.app() != nil }

    private lazy var db = Firestore.firestore()
    private var rooms: CollectionReference { db.collection("rooms") }
    private var tournaments: CollectionReference { db.collection("tournaments") }

    private(set) var me: GamePlayerID?

    // MARK: - Sign in

    /// Uses the account from Log In (F1). If nobody is logged in yet, signs in anonymously
    /// so Rooms and Tournaments can still be tested on their own.
    func signIn() async throws -> GamePlayerID {
        if let me, me.uid == Auth.auth().currentUser?.uid { return me }

        let user: FirebaseAuth.User
        if let current = Auth.auth().currentUser {
            user = current
        } else {
            user = try await Auth.auth().signInAnonymously().user
        }

        // name: profile saved by F1 → Firebase display name → "Player AB12"
        var name = ""
        if let profile = try? await db.collection("users").document(user.uid).getDocument() {
            name = profile.get("name") as? String ?? ""
        }
        if name.isEmpty { name = user.displayName ?? "" }
        if name.isEmpty { name = "Player " + user.uid.prefix(4).uppercased() }

        let id = GamePlayerID(uid: user.uid, name: name)
        me = id
        return id
    }

    // MARK: - Rooms

    /// Saves a new room. The room code is the document id, so joining by code is one read.
    func createRoom(_ room: Room) async throws -> Room {
        let me = try await signIn()
        var room = room
        room.hostName = me.name
        room.players = [RoomPlayer(id: me.uid, name: me.name, isHost: true)]

        // make sure no other room is using the same code
        for _ in 0..<5 {
            let existing = try await rooms.document(room.code).getDocument()
            if !existing.exists { break }
            room.code = Room.makeCode()
        }
        room.id = room.code
        try await rooms.document(room.code).setData(Self.data(for: room))
        return room
    }

    /// Finds the room with this code and adds me to its players.
    func joinRoom(code: String) async throws -> Room {
        let me = try await signIn()
        let reference = rooms.document(code)
        guard var room = Self.room(from: try await reference.getDocument()) else {
            throw GameFirebaseError.roomNotFound
        }
        if room.players.contains(where: { $0.id == me.uid }) { return room }
        guard room.status == .waiting else { throw GameFirebaseError.roomStarted }
        guard !room.isFull else { throw GameFirebaseError.roomFull }

        let player = RoomPlayer(id: me.uid, name: me.name)
        try await reference.updateData(["players.\(me.uid)": Self.data(for: player, order: Date().timeIntervalSince1970)])
        room.players.append(player)
        return room
    }

    /// Calls `onChange` every time the room changes (nil = the room was deleted).
    func listenToRoom(code: String, onChange: @escaping (Room?) -> Void) -> ListenerRegistration {
        rooms.document(code).addSnapshotListener { snapshot, _ in
            guard let snapshot else { return }
            onChange(Self.room(from: snapshot))
        }
    }

    func setReady(code: String, uid: String, isReady: Bool) async throws {
        try await rooms.document(code).updateData(["players.\(uid).isReady": isReady])
    }

    func setStatus(code: String, _ status: Room.Status) async throws {
        try await rooms.document(code).updateData(["status": status.rawValue])
    }

    func setAnswered(code: String, uid: String, count: Int) async throws {
        try await rooms.document(code).updateData(["players.\(uid).answered": count])
    }

    func setScore(code: String, uid: String, score: Int, finished: Int) async throws {
        try await rooms.document(code).updateData(["players.\(uid).score": score,
                                                   "players.\(uid).finished": finished])
    }

    /// The host opens a question for every phone in the room.
    func setCurrentQuestion(code: String, _ index: Int) async throws {
        try await rooms.document(code).updateData(["currentQuestion": index])
    }

    /// "I'm still connected." Returns when the server has received it.
    func sendHeartbeat(code: String, uid: String) async throws {
        try await rooms.document(code).updateData(["players.\(uid).heartbeat": Date().timeIntervalSince1970])
    }

    /// "Play Again": the given players start from 0 and must press Ready again.
    /// The host also moves the room back to the lobby.
    func resetRoom(code: String, players: [RoomPlayer], isHost: Bool) async throws {
        var changes: [String: Any] = [:]
        for player in players {
            changes["players.\(player.id).score"] = 0
            changes["players.\(player.id).answered"] = 0
            changes["players.\(player.id).finished"] = 0
            changes["players.\(player.id).isReady"] = player.isHost
        }
        if isHost {
            changes["status"] = Room.Status.waiting.rawValue
            changes["currentQuestion"] = 0
        }
        try await rooms.document(code).updateData(changes)
    }

    /// The host closes the room. A player only removes themself.
    func leaveRoom(code: String, uid: String, isHost: Bool) async throws {
        if isHost {
            try await rooms.document(code).delete()
        } else {
            try await rooms.document(code).updateData(["players.\(uid)": FieldValue.delete()])
        }
    }

    // MARK: - Tournaments

    /// Calls `onChange` with every tournament each time any of them changes.
    func listenToTournaments(onChange: @escaping ([Tournament]) -> Void) -> ListenerRegistration {
        tournaments.addSnapshotListener { snapshot, _ in
            guard let snapshot else { return }
            onChange(snapshot.documents.compactMap { Self.tournament(from: $0) })
        }
    }

    func createTournament(_ tournament: Tournament) async throws -> Tournament {
        let me = try await signIn()
        var tournament = tournament
        tournament.hostID = me.uid
        tournament.hostName = me.name
        tournament.players = []
        try await tournaments.document(tournament.id).setData(Self.data(for: tournament))
        return tournament
    }

    /// Edit: only the fields on the form change, so players who joined are kept.
    func saveTournament(_ tournament: Tournament) async throws {
        try await tournaments.document(tournament.id).updateData([
            "name": tournament.name,
            "date": Timestamp(date: tournament.date),
            "category": tournament.category.rawValue,
            "maxPlayers": tournament.maxPlayers,
            "prize": tournament.prize,
            "rounds": tournament.rounds.map { Self.data(for: $0) },
            "approval": tournament.approval.rawValue,
            "rejectionReason": tournament.rejectionReason
        ])
    }

    /// The admin's answer to a tournament request. The Firestore rules only let admins approve.
    func setApproval(tournamentID: String, _ approval: Tournament.Approval, reason: String = "") async throws {
        let document = tournaments.document(tournamentID)
        try await withTimeout(seconds: 10) {
            try await document.updateData(["approval": approval.rawValue, "rejectionReason": reason])
        }
    }

    func setStatus(tournamentID: String, _ status: Tournament.Status, playedRounds: Int? = nil) async throws {
        var changes: [String: Any] = ["status": status.rawValue]
        if let playedRounds { changes["playedRounds"] = playedRounds }
        try await tournaments.document(tournamentID).updateData(changes)
    }

    func deleteTournament(_ id: String) async throws {
        try await tournaments.document(id).delete()
    }

    /// Adds me to the tournament if there is still a place.
    func joinTournament(_ id: String) async throws {
        let me = try await signIn()
        let reference = tournaments.document(id)
        guard let tournament = Self.tournament(from: try await reference.getDocument()) else {
            throw GameFirebaseError.tournamentNotFound
        }
        if tournament.players.contains(where: { $0.id == me.uid }) { return }
        guard tournament.status == .upcoming else { throw GameFirebaseError.tournamentClosed }
        guard !tournament.isFull else { throw GameFirebaseError.tournamentFull }

        try await reference.updateData([
            "players.\(me.uid)": ["name": me.name,
                                  "roundScores": [Int](),
                                  "joinedAt": Date().timeIntervalSince1970]
        ])
    }

    func leaveTournament(_ id: String, uid: String) async throws {
        try await tournaments.document(id).updateData(["players.\(uid)": FieldValue.delete()])
    }

    /// Saves all my round scores (the new round score is the last one).
    func saveRoundScores(tournamentID: String, uid: String, scores: [Int]) async throws {
        try await tournaments.document(tournamentID).updateData(["players.\(uid).roundScores": scores])
    }

    // MARK: - Converting to and from Firestore

    private static func data(for room: Room) -> [String: Any] {
        let now = Date().timeIntervalSince1970
        var players: [String: Any] = [:]
        for (index, player) in room.players.enumerated() {
            players[player.id] = data(for: player, order: now + Double(index))
        }
        return [
            "code": room.code,
            "hostName": room.hostName,
            "category": room.category.rawValue,
            "difficulty": room.difficulty.rawValue,
            "maxPlayers": room.maxPlayers,
            "questionCount": room.questionCount,
            "isPrivate": room.isPrivate,
            "status": room.status.rawValue,
            "currentQuestion": room.currentQuestion,
            "quizTitle": room.quizTitle ?? "",
            "quizID": room.quizID ?? "",
            "questions": room.questions.map { data(for: $0) },
            "secondsPerQuestion": room.secondsPerQuestion,
            "players": players,
            "createdAt": FieldValue.serverTimestamp()
        ]
    }

    static func data(for question: GameQuestion) -> [String: Any] {
        ["id": question.id,
         "text": question.text,
         "options": question.options,
         "correctIndex": question.correctIndex,
         "hasPicture": question.hasPicture]
    }

    /// Skips a question that can't be shown, instead of stopping the game.
    static func questions(from value: Any?) -> [GameQuestion] {
        (value as? [[String: Any]] ?? []).compactMap { data in
            guard let text = data["text"] as? String, let options = data["options"] as? [String],
                  let correct = data["correctIndex"] as? Int,
                  (1...4).contains(options.count), options.indices.contains(correct) else { return nil }
            return GameQuestion(id: data["id"] as? String ?? text, text: text, options: options, correctIndex: correct,
                                hasPicture: data["hasPicture"] as? Bool ?? false)
        }
    }

    /// A player as Firestore fields.
    private static func data(for player: RoomPlayer, order: Double) -> [String: Any] {
        ["name": player.name,
         "isHost": player.isHost,
         "isReady": player.isReady,
         "score": player.score,
         "answered": player.answered,
         "finished": player.finished,
         "heartbeat": player.heartbeat,
         "joinedAt": order]
    }

    /// A room from its Firestore document.
    private static func room(from snapshot: DocumentSnapshot) -> Room? {
        guard let data = snapshot.data() else { return nil }
        let playerData = data["players"] as? [String: [String: Any]] ?? [:]
        let players = playerData
            // a late write from a phone that was already removed has no name
            .filter { $0.value["name"] != nil }
            .map { uid, value in
                (order: value["joinedAt"] as? Double ?? 0,
                 player: RoomPlayer(id: uid,
                                    name: value["name"] as? String ?? "Player",
                                    isHost: value["isHost"] as? Bool ?? false,
                                    isReady: value["isReady"] as? Bool ?? false,
                                    score: value["score"] as? Int ?? 0,
                                    answered: value["answered"] as? Int ?? 0,
                                    finished: value["finished"] as? Int ?? 0,
                                    heartbeat: value["heartbeat"] as? Double ?? 0))
            }
            .sorted { $0.order < $1.order }
            .map(\.player)

        return Room(id: snapshot.documentID,
                    code: data["code"] as? String ?? snapshot.documentID,
                    hostName: data["hostName"] as? String ?? "",
                    category: Room.Category(rawValue: data["category"] as? String ?? "") ?? .general,
                    difficulty: Room.Difficulty(rawValue: data["difficulty"] as? String ?? "") ?? .medium,
                    maxPlayers: data["maxPlayers"] as? Int ?? 6,
                    questionCount: data["questionCount"] as? Int ?? 5,
                    isPrivate: data["isPrivate"] as? Bool ?? false,
                    players: players,
                    status: Room.Status(rawValue: data["status"] as? String ?? "") ?? .waiting,
                    currentQuestion: data["currentQuestion"] as? Int ?? 0,
                    quizTitle: (data["quizTitle"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                    quizID: (data["quizID"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                    questions: questions(from: data["questions"]),
                    secondsPerQuestion: max(5, data["secondsPerQuestion"] as? Int ?? 15))
    }

    /// A tournament as Firestore fields.
    private static func data(for tournament: Tournament) -> [String: Any] {
        var players: [String: Any] = [:]
        for (index, player) in tournament.players.enumerated() {
            players[player.id] = ["name": player.name,
                                  "roundScores": player.roundScores,
                                  "joinedAt": Date().timeIntervalSince1970 + Double(index)]
        }
        return [
            "name": tournament.name,
            "code": tournament.code,
            "hostID": tournament.hostID,
            "hostName": tournament.hostName,
            "date": Timestamp(date: tournament.date),
            "category": tournament.category.rawValue,
            "maxPlayers": tournament.maxPlayers,
            "prize": tournament.prize,
            "status": tournament.status.rawValue,
            "playedRounds": tournament.playedRounds,
            "rounds": tournament.rounds.map { data(for: $0) },
            "players": players,
            "approval": tournament.approval.rawValue,
            "rejectionReason": tournament.rejectionReason
        ]
    }

    /// A round as Firestore fields.
    private static func data(for round: TournamentRound) -> [String: Any] {
        var data: [String: Any] = ["id": round.id,
                                   "quizTitle": round.quiz?.title ?? "",
                                   "questionCount": round.quiz?.questionCount ?? 0]
        if let quiz = round.quiz, !quiz.questions.isEmpty {
            data["category"] = quiz.category?.rawValue ?? ""
            data["secondsPerQuestion"] = quiz.secondsPerQuestion
            data["quizID"] = quiz.quizID ?? ""
            data["questions"] = quiz.questions.map { Self.data(for: $0) }
        }
        return data
    }

    /// A tournament from its Firestore document.
    private static func tournament(from snapshot: DocumentSnapshot) -> Tournament? {
        guard let data = snapshot.data() else { return nil }

        let rounds = (data["rounds"] as? [[String: Any]] ?? []).map { value in
            let title = value["quizTitle"] as? String ?? ""
            return TournamentRound(id: value["id"] as? String ?? UUID().uuidString,
                                   quiz: title.isEmpty ? nil
                                       : TournamentQuiz(title: title,
                                                        questionCount: value["questionCount"] as? Int ?? 5,
                                                        category: Room.Category(rawValue: value["category"] as? String ?? ""),
                                                        quizID: (value["quizID"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                                                        questions: questions(from: value["questions"]),
                                                        secondsPerQuestion: max(5, value["secondsPerQuestion"] as? Int ?? 15)))
        }

        let playerData = data["players"] as? [String: [String: Any]] ?? [:]
        let players = playerData
            .map { uid, value in
                (order: value["joinedAt"] as? Double ?? 0,
                 player: TournamentPlayer(id: uid,
                                          name: value["name"] as? String ?? "Player",
                                          roundScores: value["roundScores"] as? [Int] ?? []))
            }
            .sorted { $0.order < $1.order }
            .map(\.player)

        return Tournament(id: snapshot.documentID,
                          name: data["name"] as? String ?? "Tournament",
                          code: data["code"] as? String ?? "",
                          hostName: data["hostName"] as? String ?? "",
                          date: (data["date"] as? Timestamp)?.dateValue() ?? .now,
                          category: Room.Category(rawValue: data["category"] as? String ?? "") ?? .general,
                          maxPlayers: data["maxPlayers"] as? Int ?? 16,
                          rounds: rounds,
                          players: players,
                          status: Tournament.Status(rawValue: data["status"] as? String ?? "") ?? .upcoming,
                          playedRounds: data["playedRounds"] as? Int ?? 0,
                          prize: data["prize"] as? String ?? "Winner badge + 500 XP",
                          hostID: data["hostID"] as? String ?? "",
                          // tournaments made before approvals existed stay open
                          approval: Tournament.Approval(rawValue: data["approval"] as? String ?? "") ?? .approved,
                          rejectionReason: data["rejectionReason"] as? String ?? "")
    }
}
