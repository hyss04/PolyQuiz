//
//  Tournaments.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//
//  Feature 9: Tournament Creation & Management (Jaffar Abdulrasool - 202300694)
//

import SwiftUI
import FirebaseFirestore

// MARK: - Model

/// A quiz the host can pick for a round.
struct TournamentQuiz: Identifiable, Codable, Hashable {
    var title: String
    var questionCount: Int
    /// Set for a created quiz, and saved with the round so everyone plays the same questions.
    var category: Room.Category?
    var quizID: String?
    var questions: [GameQuestion] = []
    var secondsPerQuestion = 15
    var id: String { title }
}

extension TournamentQuiz {
    init(_ quiz: PlayableQuiz) {
        self.init(title: quiz.title, questionCount: quiz.questions.count, category: quiz.roomCategory,
                  quizID: quiz.id, questions: quiz.gameQuestions, secondsPerQuestion: quiz.secondsPerQuestion)
    }
}

/// One round: the quiz it uses (or mixed questions) and its state.
struct TournamentRound: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var quiz: TournamentQuiz?          // nil = host has not picked a quiz yet
}

/// One player in a tournament, with the points of every round.
struct TournamentPlayer: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var name: String
    var roundScores: [Int] = []        // one score for each played round

    var total: Int { roundScores.reduce(0, +) }

    func score(inRound index: Int) -> Int? {
        roundScores.indices.contains(index) ? roundScores[index] : nil
    }
}

/// A tournament as it is saved in Firestore.
struct Tournament: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var name: String
    var code: String
    var hostName: String
    var date: Date
    var category: Room.Category
    var maxPlayers: Int
    var rounds: [TournamentRound]
    var players: [TournamentPlayer] = []
    var status: Status = .upcoming
    var playedRounds = 0
    var prize = "Winner badge + 500 XP"
    var hostID = ""                    // Firebase user id of the Challenge Host
    var approval: Approval = .approved // a Challenge Host asks an admin first; admins don't have to
    var rejectionReason = ""

    /// An admin decides whether a host's tournament is shown to players.
    enum Approval: String, Codable {
        case pending = "Pending"
        case approved = "Approved"
        case rejected = "Rejected"
    }

    /// From draft to finished.
    enum Status: String, Codable {
        case draft = "Draft"
        case upcoming = "Upcoming"
        case live = "Live"
        case finished = "Finished"
    }

    var isFull: Bool { players.count >= maxPlayers }
    var joinedProgress: Double { Double(players.count) / Double(max(maxPlayers, 1)) }
    var currentRoundNumber: Int { min(playedRounds + 1, rounds.count) }
    /// Rounds that already have scores. Online, the live round counts as soon as one player finishes it.
    var roundsWithScores: Int {
        min(max(playedRounds, players.map(\.roundScores.count).max() ?? 0), rounds.count)
    }
    var isLastRound: Bool { playedRounds + 1 >= rounds.count }
    var ranked: [TournamentPlayer] { players.sorted { $0.total > $1.total } }

    var roundProgress: Double {
        let done = status == .live ? currentRoundNumber : playedRounds
        return Double(done) / Double(max(rounds.count, 1))
    }

    var statusText: String {
        if approval == .pending { return "Waiting for approval" }
        if approval == .rejected { return "Rejected" }
        return status == .live ? "Live · Round \(currentRoundNumber)/\(rounds.count)" : status.rawValue
    }

    var dateText: String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
    }

    /// Invite code with letters and numbers, e.g. "QZ-7K2P".
    static func makeCode() -> String {
        "QZ-" + Room.makeCode(length: 4)
    }

    /// Saves the scores of the round that was just played and moves to the next one.
    mutating func finishRound(myName: String, myScore: Int?, gameScores: [String: Int] = [:]) {
        guard status != .finished, playedRounds < rounds.count else { return }
        for index in players.indices {
            let name = players[index].name
            let score: Int
            if name == myName, let myScore {
                score = myScore
            } else if let fromGame = gameScores[name] {
                score = fromGame
            } else {
                score = Int.random(in: 300...750)      // sample data
            }
            // a player who joined late gets 0 for the rounds they missed
            while players[index].roundScores.count < playedRounds {
                players[index].roundScores.append(0)
            }
            players[index].roundScores.append(score)
        }
        playedRounds += 1
        status = playedRounds == rounds.count ? .finished : .live
    }
}

// MARK: - Sample data

extension TournamentQuiz {
    static let samples: [TournamentQuiz] = [
        TournamentQuiz(title: "Bahrain History", questionCount: 10),
        TournamentQuiz(title: "Science Starter", questionCount: 10),
        TournamentQuiz(title: "General Knowledge", questionCount: 15),
        TournamentQuiz(title: "World Capitals", questionCount: 10),
        TournamentQuiz(title: "Math Sprint", questionCount: 12)
    ]
}

extension Tournament {
    private static let names = ["Noor", "Khalid", "You", "Maryam", "Faisal", "Layla",
                                "Ahmed", "Sara", "Ali", "Zainab", "Hasan", "Yousif"]

    /// Players with fixed scores so the screens always look the same.
    private static func samplePlayers(_ count: Int, played: Int, withMe: Bool = true) -> [TournamentPlayer] {
        let list = withMe ? names : names.filter { $0 != "You" } + ["Mohammed"]
        return list.prefix(count).enumerated().map { index, name in
            let scores = (0..<played).map { round in 760 - index * 35 - ((index + round) % 3) * 20 }
            return TournamentPlayer(name: name, roundScores: scores)
        }
    }

    private static func day(_ day: Int, _ month: Int, hour: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .now
    }

    private static func rounds(_ quizzes: [TournamentQuiz?]) -> [TournamentRound] {
        quizzes.map { TournamentRound(quiz: $0) }
    }

    private static let quiz = TournamentQuiz.samples

    /// Tournaments the host ("You") created - used in My Tournaments.
    static let hostedSamples: [Tournament] = [
        Tournament(name: "Campus Quiz Cup", code: "QZ-7K2P", hostName: "You",
                   date: day(15, 12, hour: 18), category: .general, maxPlayers: 16,
                   rounds: rounds([quiz[0], quiz[1], quiz[2]]),
                   players: samplePlayers(12, played: 1), status: .live, playedRounds: 1),
        Tournament(name: "Bahrain Challenge", code: "QZ-B4MX", hostName: "You",
                   date: day(21, 12, hour: 20), category: .bahrain, maxPlayers: 20,
                   rounds: rounds([quiz[0], quiz[3]]),
                   players: samplePlayers(8, played: 0), status: .upcoming),
        Tournament(name: "Science Cup", code: "QZ-S9TR", hostName: "You",
                   date: day(24, 12, hour: 17), category: .science, maxPlayers: 16,
                   rounds: rounds([quiz[1], quiz[4], quiz[2]]),
                   players: [], status: .draft),
        Tournament(name: "Winter Quiz Cup", code: "QZ-W2NE", hostName: "You",
                   date: day(5, 12, hour: 19), category: .general, maxPlayers: 12,
                   rounds: rounds([quiz[2], quiz[3], quiz[0]]),
                   players: samplePlayers(8, played: 3), status: .finished, playedRounds: 3)
    ]

    /// Tournaments made by other hosts - used in the player's Tournaments list.
    static let publicSamples: [Tournament] = [
        Tournament(name: "Campus Quiz Cup", code: "QZ-7K2P", hostName: "Poly Student Club",
                   date: day(15, 12, hour: 18), category: .general, maxPlayers: 16,
                   rounds: rounds([quiz[0], quiz[1], quiz[2]]),
                   players: samplePlayers(12, played: 0, withMe: false)),
        Tournament(name: "Bahrain Challenge", code: "QZ-H8DQ", hostName: "Bahrain Quiz Society",
                   date: day(16, 12, hour: 20), category: .bahrain, maxPlayers: 20,
                   rounds: rounds([quiz[0], quiz[3]]),
                   players: samplePlayers(8, played: 0, withMe: false)),
        Tournament(name: "Science Cup", code: "QZ-R3VK", hostName: "Science Club",
                   date: day(19, 12, hour: 17), category: .science, maxPlayers: 12,
                   rounds: rounds([quiz[1], quiz[4]]),
                   players: samplePlayers(12, played: 0, withMe: false)),
        Tournament(name: "Poly Masters", code: "QZ-M5TP", hostName: "IT Society",
                   date: day(12, 12, hour: 16), category: .general, maxPlayers: 16,
                   rounds: rounds([quiz[2], quiz[4], quiz[3]]),
                   players: samplePlayers(10, played: 1), status: .live, playedRounds: 1),
        Tournament(name: "Autumn Cup", code: "QZ-A6CY", hostName: "Poly Student Club",
                   date: day(28, 11, hour: 18), category: .general, maxPlayers: 12,
                   rounds: rounds([quiz[3], quiz[0], quiz[1]]),
                   players: samplePlayers(9, played: 3), status: .finished, playedRounds: 3)
    ]
}

// MARK: - ViewModel

enum TournamentFilter: String, CaseIterable {
    case upcoming = "Upcoming", live = "Live", finished = "Finished"

    func matches(_ status: Tournament.Status) -> Bool {
        switch self {
        case .upcoming: status == .upcoming || status == .draft
        case .live:     status == .live
        case .finished: status == .finished
        }
    }
}

/// The screens a tournament can open.
enum TournamentRoute: Hashable {
    case create
    case edit(String)
    case manage(String)
    case details(String)
    case standings(String)
    case winners(String)
}

/// Holds the tournaments, the navigation path and all the actions.
@Observable
final class TournamentsViewModel {
    var tournaments: [Tournament]
    var path: [TournamentRoute] = []
    var pendingBanner: GameBanner?      // shown by the next screen that opens
    var myName: String
    var myID = ""                       // Firebase user id ("" = sample data)
    /// Admins approve tournaments, so their own don't need it.
    var isAdmin = false
    var isLoading = false
    var errorMessage: String?

    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private let firebase = GameFirebase.shared

    init(tournaments: [Tournament], myName: String = "You") {
        self.tournaments = tournaments
        self.myName = myName
    }

    var isOnline: Bool { !myID.isEmpty }

    /// Online by user id, because two players can have the same name.
    func isMe(_ player: TournamentPlayer) -> Bool {
        isOnline ? player.id == myID : player.name == myName
    }

    func isJoined(_ tournament: Tournament) -> Bool {
        tournament.players.contains(where: isMe)
    }

    /// True when I already saved a score for the round that is live now.
    func hasPlayedCurrentRound(_ tournament: Tournament) -> Bool {
        guard let me = tournament.players.first(where: isMe) else { return false }
        return me.roundScores.count > tournament.playedRounds
    }

    // MARK: Live updates

    /// Signs in, then keeps `tournaments` in step with Firestore.
    /// Host mode shows only my tournaments; player mode shows every published and approved one.
    func connect(hostOnly: Bool) async {
        guard GameFirebase.isAvailable, listener == nil else { return }
        tournaments = []                    // no sample data while Firestore loads
        isLoading = true
        do {
            let me = try await firebase.signIn()
            myID = me.uid
            myName = me.name
            tournaments = []
            listener = firebase.listenToTournaments { [weak self] all in
                guard let self else { return }
                self.tournaments = all.filter {
                    hostOnly ? $0.hostID == me.uid : $0.status != .draft && $0.approval == .approved
                }
                self.isLoading = false
            }
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    /// Runs a Firestore change; if it fails, the next screen shows a red banner.
    private func save(_ work: @escaping () async throws -> Void) {
        guard isOnline else { return }          // sample data: nothing to save
        Task {
            do {
                try await work()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func tournament(_ id: String) -> Tournament? {
        tournaments.first { $0.id == id }
    }

    func tournaments(in filter: TournamentFilter) -> [Tournament] {
        tournaments.filter { filter.matches($0.status) }.sorted { $0.date < $1.date }
    }

    func takeBanner() -> GameBanner? {
        defer { pendingBanner = nil }
        return pendingBanner
    }

    private func update(_ id: String, _ change: (inout Tournament) -> Void) {
        guard let index = tournaments.firstIndex(where: { $0.id == id }) else { return }
        change(&tournaments[index])
    }

    // MARK: Host actions

    func create(_ tournament: Tournament) {
        var tournament = tournament
        tournament.approval = isAdmin ? .approved : .pending
        if isOnline {
            // real players join with the code
            tournament.hostID = myID
            tournament.hostName = myName
            tournament.players = []
            save { [firebase] in _ = try await firebase.createTournament(tournament) }
        } else {
            // sample data: a few players join straight away so the host can start
            tournament.players = ([myName] + ["Noor", "Khalid", "Maryam", "Faisal"])
                .map { TournamentPlayer(name: $0) }
        }
        tournaments.append(tournament)
        pendingBanner = tournament.approval == .pending
            ? GameBanner(title: "Sent to the admin", message: "Players can join after an admin approves it.")
            : GameBanner(title: "Tournament created", message: "Share the code so players can join!")
        path = [.manage(tournament.id)]
    }

    /// Saves a new or edited tournament.
    func save(_ edited: Tournament) {
        var tournament = edited
        if tournament.approval == .rejected {       // changed after a rejection: ask again
            tournament.approval = isAdmin ? .approved : .pending
            tournament.rejectionReason = ""
        }
        update(tournament.id) { $0 = tournament }
        save { [firebase] in try await firebase.saveTournament(tournament) }
        pendingBanner = edited.approval == .rejected && tournament.approval == .pending
            ? GameBanner(title: "Sent to the admin again") : GameBanner(title: "Changes saved")
        if !path.isEmpty { path.removeLast() }
    }

    func publish(_ id: String) {
        update(id) { $0.status = .upcoming }
        save { [firebase] in try await firebase.setStatus(tournamentID: id, .upcoming) }
    }

    func start(_ id: String) {
        update(id) { $0.status = .live }
        save { [firebase] in try await firebase.setStatus(tournamentID: id, .live) }
    }

    /// Host ends the current round. Online: players saved their own scores,
    /// so only the round number and status change. Sample data makes up the scores.
    func nextRound(_ id: String) {
        guard isOnline else {
            update(id) { $0.finishRound(myName: myName, myScore: nil) }
            return
        }
        update(id) { tournament in
            tournament.playedRounds = min(tournament.playedRounds + 1, tournament.rounds.count)
            tournament.status = tournament.playedRounds == tournament.rounds.count ? .finished : .live
        }
        guard let tournament = self.tournament(id) else { return }
        save { [firebase] in
            try await firebase.setStatus(tournamentID: id, tournament.status, playedRounds: tournament.playedRounds)
        }
    }

    func cancel(_ id: String) {
        tournaments.removeAll { $0.id == id }
        save { [firebase] in try await firebase.deleteTournament(id) }
        if !path.isEmpty { path.removeLast() }
    }

    // MARK: Player actions

    func join(_ id: String) {
        update(id) { tournament in
            guard !isJoined(tournament), !tournament.isFull else { return }
            tournament.players.append(isOnline ? TournamentPlayer(id: myID, name: myName)
                                               : TournamentPlayer(name: myName))
        }
        save { [firebase] in try await firebase.joinTournament(id) }
    }

    func leave(_ id: String) {
        update(id) { $0.players.removeAll(where: isMe) }
        save { [firebase, myID] in try await firebase.leaveTournament(id, uid: myID) }
    }

    /// Saves my result after playing a round with the Rooms game screens.
    func finishRound(_ id: String, results: [RoomPlayer]) {
        let scores = Dictionary(results.map { ($0.name, $0.score) }, uniquingKeysWith: { first, _ in first })
        let me = myName
        guard isOnline else {
            update(id) { tournament in
                tournament.finishRound(myName: me, myScore: scores[me], gameScores: scores)
            }
            return
        }
        // Online: save only my score for the live round. The host moves to the next round.
        guard let tournament = self.tournament(id),
              let index = tournament.players.firstIndex(where: isMe) else { return }
        var roundScores = tournament.players[index].roundScores
        while roundScores.count < tournament.playedRounds { roundScores.append(0) }   // missed rounds
        roundScores = Array(roundScores.prefix(tournament.playedRounds)) + [scores[me] ?? 0]
        update(id) { $0.players[index].roundScores = roundScores }
        save { [firebase, myID] in
            try await firebase.saveRoundScores(tournamentID: id, uid: myID, scores: roundScores)
        }
    }

    /// The round is played with the Rooms game screens, so build a Room for it.
    func roundRoom(for tournament: Tournament) -> Room {
        let index = min(tournament.playedRounds, tournament.rounds.count - 1)
        let quiz = tournament.rounds[index].quiz
        let questions = quiz?.questionCount ?? 5
        // sample data: the game shows you and up to 4 other players with made-up scores.
        // Online: you play the round on your own; everyone's real score is in Standings.
        let others = isOnline ? [] : tournament.players.map(\.name).filter { $0 != myName }.prefix(4)
        // each round gets its own questions (seed = tournament code + round)
        var room = Room(code: "\(tournament.code)-R\(index + 1)",
                        hostName: tournament.hostName,
                        category: quiz?.category ?? tournament.category,
                        difficulty: .medium,
                        maxPlayers: tournament.maxPlayers,
                        questionCount: min(questions, QuestionBank.count(for: tournament.category)),
                        isPrivate: true,
                        players: ([myName] + others).map { RoomPlayer(name: $0, isReady: true) })
        if let quiz, !quiz.questions.isEmpty {
            room.quizTitle = quiz.title
            room.quizID = quiz.quizID
            room.questions = quiz.questions
            room.secondsPerQuestion = quiz.secondsPerQuestion
        }
        return room
    }
}

// MARK: - Small shared views

struct TournamentStatusBadge: View {
    let tournament: Tournament

    var body: some View {
        let status = tournament.status
        Text(tournament.statusText)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(tournament.approval == .pending ? .black
                             : tournament.approval == .rejected || status == .live ? .white : Theme.ink)
            .background(tournament.approval == .pending ? Theme.warning
                        : tournament.approval == .rejected ? Theme.danger
                        : status == .live ? Theme.success : status == .draft ? Theme.muted : Color.clear,
                        in: .capsule)
            .overlay(Capsule().stroke(Theme.outline, lineWidth: 1))
    }
}

/// Bar that shows how far the round is.
struct GameProgressBar: View {
    var value: Double                  // 0...1
    var color: Color = Theme.action

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.muted)
                Capsule().fill(color)
                    .frame(width: geo.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 6)
        .overlay(Capsule().stroke(Theme.outline, lineWidth: 1))
        .accessibilityElement()
        .accessibilityValue("\(Int(value * 100)) percent")
    }
}

/// Light-cyan card with the invite code and a Share button.
struct TournamentCodeCard: View {
    let tournament: Tournament

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("INVITE CODE")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(tournament.code)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.ink)
            }
            .accessibilityElement(children: .combine)

            Spacer()

            ShareLink(item: "Join my PolyQuiz tournament \"\(tournament.name)\" with the code \(tournament.code)") {
                Text("Share")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.onSelected)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Theme.selected, in: .capsule)
            }
        }
        .padding()
        .pqCard(fill: Theme.highlight)
    }
}

/// One player's place, name and points in a tournament.
struct TournamentScoreRow: View {
    let rank: Int
    let name: String
    let points: Int?
    var isMe = false
    var showAvatar = false

    var body: some View {
        HStack(spacing: 12) {
            RankMedal(rank: rank)
            if showAvatar {
                GameAvatar(name: name, size: 28)
            }
            Text(name)
                .font(.subheadline.weight(.semibold))
            Spacer()
            Text(points.map { "\($0.formatted()) pts" } ?? "-")
                .font(.subheadline.bold())
                .monospacedDigit()
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .pqCard(fill: isMe ? Theme.highlight : Theme.surface, shadow: isMe)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rank \(rank), \(name), \(points.map { "\($0) points" } ?? "no score yet")")
    }
}

/// Players sorted for one round (or overall when round == nil).
private func tournamentRanking(_ tournament: Tournament, round: Int?) -> [(player: TournamentPlayer, points: Int?)] {
    if let round {
        return tournament.players
            .map { ($0, $0.score(inRound: round)) }
            .sorted { ($0.1 ?? -1) > ($1.1 ?? -1) }
    }
    return tournament.ranked.map { ($0, Optional($0.total)) }
}

// MARK: - Host: My Tournaments

struct MyTournamentsView: View {
    let viewModel: TournamentsViewModel
    @State private var filter: TournamentFilter = .upcoming     // new ones and requests are here

    var body: some View {
        let items = viewModel.tournaments(in: filter)

        List {
            GameSegmented(options: TournamentFilter.allCases, selection: $filter) { $0.rawValue }
                .gameListRow(top: 16)

            if items.isEmpty {
                Text("No \(filter.rawValue.lowercased()) tournaments yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .gameListRow(top: 32)
            }

            ForEach(items) { tournament in
                Button {
                    viewModel.path.append(.manage(tournament.id))
                } label: {
                    hostCard(tournament)
                }
                .buttonStyle(.plain)
                .gameListRow()
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .safeAreaInset(edge: .bottom) {
            Button("Create Tournament") { viewModel.path.append(.create) }
                .buttonStyle(.gamePrimary)
                .padding()
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
                .background(Theme.background)
        }
        .gameNavBar("My Tournaments")
    }

    /// One of the host's own tournaments in the list.
    private func hostCard(_ tournament: Tournament) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tournament.name)
                .font(.subheadline.bold())
            HStack(spacing: 8) {
                TournamentStatusBadge(tournament: tournament)
                Text(tournament.status == .draft ? "Not published"
                                                 : "\(tournament.players.count) / \(tournament.maxPlayers) players")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if tournament.status != .draft {
                GameProgressBar(value: tournament.status == .upcoming ? tournament.joinedProgress
                                                                      : tournament.roundProgress,
                                color: Theme.cyan)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pqCard()
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the tournament")
    }
}

// MARK: - Host: Create / Edit Tournament

struct CreateTournamentView: View {
    var editing: Tournament?
    var onSave: (Tournament) -> Void

    @State private var name: String
    @State private var date: Date
    @State private var category: Room.Category
    @State private var maxPlayers: Int
    @State private var rounds: [TournamentRound]
    @State private var showErrors = false
    @State private var showDatePicker = false
    @State private var banner: GameBanner?
    @State private var quizzes = QuestionBank.quizzes

    init(editing: Tournament? = nil, onSave: @escaping (Tournament) -> Void = { _ in }) {
        self.editing = editing
        self.onSave = onSave
        _name = State(initialValue: editing?.name ?? "")
        _date = State(initialValue: editing?.date ?? Date.now.addingTimeInterval(7 * 24 * 3600))
        _category = State(initialValue: editing?.category ?? .general)
        _maxPlayers = State(initialValue: editing?.maxPlayers ?? 16)
        _rounds = State(initialValue: editing?.rounds ?? [TournamentRound(), TournamentRound(), TournamentRound()])
    }

    private var nameMissing: Bool { name.trimmingCharacters(in: .whitespaces).isEmpty }
    private var isValid: Bool { !nameMissing && rounds.allSatisfy { $0.quiz != nil } }
    private var minPlayers: Int { max(2, editing?.players.count ?? 0) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                field("Tournament name") {
                    TextField("Tournament name", text: $name)
                        .textInputAutocapitalization(.words)
                        .padding(12)
                        .background(Theme.surface, in: .rect(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8)
                            .stroke(showErrors && nameMissing ? Theme.danger : Theme.outline, lineWidth: Theme.border))
                    if showErrors && nameMissing {
                        Label("Enter a tournament name", systemImage: "exclamationmark.circle")
                            .font(.caption)
                            .foregroundStyle(Theme.danger)
                    }
                }

                field("Date") {
                    Button { showDatePicker = true } label: {
                        HStack {
                            Text(date.formatted(.dateTime.day().month(.abbreviated).year().hour().minute()))
                            Spacer()
                            Image(systemName: "calendar")
                        }
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                        .padding(12)
                        .pqCard(shadow: false)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Date, \(date.formatted(date: .long, time: .shortened))")
                }

                field("Category") {
                    Menu {
                        Picker("Category", selection: $category) {
                            ForEach(Room.Category.allCases) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                    } label: {
                        HStack {
                            Text(category.rawValue)
                            Spacer()
                            Image(systemName: "chevron.down")
                        }
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                        .padding(12)
                        .pqCard(shadow: false)
                    }
                    .accessibilityLabel("Category, \(category.rawValue)")
                }

                field("Max players") {
                    GameStepperRow(label: "Max players", value: $maxPlayers, range: minPlayers...32)
                }

                Text("Rounds")
                    .font(.headline)
                    .padding(.top, 4)

                ForEach(Array(rounds.enumerated()), id: \.element.id) { index, round in
                    roundRow(index: index, round: round)
                }

                if rounds.count < 5 {
                    Button {
                        withAnimation { rounds.append(TournamentRound()) }
                    } label: {
                        Text("+ Add Round")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .overlay(RoundedRectangle(cornerRadius: 8)
                                .stroke(Theme.outline, style: StrokeStyle(lineWidth: 1, dash: [5])))
                    }
                    .buttonStyle(.plain)
                }

                Button(editing == nil ? "Create Tournament" : "Save Changes", action: submit)
                    .buttonStyle(.gamePrimary)
                    .padding(.top, 8)
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar(editing == nil ? "Create Tournament" : "Edit Tournament")
        .gameBanner($banner)
        .task {
            await QuestionBank.refresh()
            quizzes = QuestionBank.quizzes
        }
        .sheet(isPresented: $showDatePicker) {
            TournamentDatePickerSheet(date: $date)
                .presentationDetents([.large])
                .presentationBackground(Theme.sheet)
        }
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            content()
        }
    }

    /// Mixed questions: 5, 10 or 15 of them, never more than the category has.
    private var mixedQuizzes: [TournamentQuiz] {
        [5, 10, 15].filter { $0 <= QuestionBank.count(for: category) }
            .map { TournamentQuiz(title: "Mixed questions", questionCount: $0) }
    }

    /// One round on the create screen, with its quiz.
    private func roundRow(index: Int, round: TournamentRound) -> some View {
        let missing = showErrors && round.quiz == nil

        return Menu {
            if !quizzes.isEmpty {
                Section("Made by Quiz Creators") {
                    ForEach(quizzes) { quiz in
                        Button { rounds[index].quiz = TournamentQuiz(quiz) } label: {
                            Text(quiz.title)
                            Text(quiz.details)
                        }
                    }
                }
            }
            Section("Mixed questions · \(category.rawValue)") {
                ForEach(mixedQuizzes, id: \.questionCount) { quiz in
                    Button("\(quiz.questionCount) questions") { rounds[index].quiz = quiz }
                }
            }
            if rounds.count > 1 {
                Divider()
                Button("Remove round", role: .destructive) {
                    withAnimation { _ = rounds.remove(at: index) }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text("Round \(index + 1)")
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.ink)
                Spacer()
                Group {
                    Text(round.quiz.map { "\($0.title) · \($0.questionCount)" } ?? (missing ? "Select a quiz" : "Select quiz"))
                    Image(systemName: "chevron.down")
                }
                .font(.caption)
                .foregroundStyle(missing ? Theme.danger : round.quiz == nil ? .secondary : Theme.ink)
            }
            .padding(12)
            .background(Theme.surface, in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(missing ? Theme.danger : Theme.outline, lineWidth: Theme.border))
            .contentShape(.rect)        // the whole row opens the menu, not only the text
        }
    }

    /// Saves the tournament, or shows what is missing.
    private func submit() {
        guard isValid else {
            withAnimation { showErrors = true }
            banner = GameBanner(title: "Please complete the required fields",
                                message: "Fix the highlighted fields and try again.",
                                style: .error)
            return
        }
        var tournament = editing ?? Tournament(name: "", code: Tournament.makeCode(), hostName: "You",
                                               date: date, category: category,
                                               maxPlayers: maxPlayers, rounds: [])
        tournament.name = name.trimmingCharacters(in: .whitespaces)
        tournament.date = date
        tournament.category = category
        tournament.maxPlayers = maxPlayers
        tournament.rounds = rounds
        onSave(tournament)
    }
}

/// Calendar to pick the day and time.
struct TournamentDatePickerSheet: View {
    @Binding var date: Date
    @State private var draft: Date
    @Environment(\.dismiss) private var dismiss

    init(date: Binding<Date>) {
        _date = date
        _draft = State(initialValue: date.wrappedValue)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Select date")
                    .font(.headline)
                    .padding(.top, 24)

                DatePicker("Date", selection: $draft, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.graphical)
                    .tint(Theme.action)

                Button("Confirm") {
                    date = draft
                    dismiss()
                }
                .buttonStyle(.gamePrimary)

                Button("Cancel") { dismiss() }
                    .buttonStyle(.gameSecondary)
            }
            .padding()
        }
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Host: Manage Tournament

struct ManageTournamentView: View {
    let viewModel: TournamentsViewModel
    let tournamentID: String

    @State private var selectedTab = 0          // round index, or rounds.count = Overall
    @State private var banner: GameBanner?
    @State private var showCancel = false

    var body: some View {
        Group {
            if let tournament = viewModel.tournament(tournamentID) {
                content(tournament)
            } else {
                ContentUnavailableView("Tournament not found", systemImage: "trophy")
            }
        }
        .gameNavBar("Tournament")
        .gameBanner($banner)
        .onAppear {
            if let pending = viewModel.takeBanner() { banner = pending }
            if let tournament = viewModel.tournament(tournamentID) {
                selectedTab = tournament.status == .finished ? tournament.rounds.count
                                                            : max(tournament.roundsWithScores - 1, 0)
            }
        }
    }

    /// Everything the host sees about one tournament.
    private func content(_ tournament: Tournament) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(tournament.name)
                        .font(.title3.bold())
                    Spacer()
                    TournamentStatusBadge(tournament: tournament)
                }

                switch tournament.approval {
                case .approved:
                    TournamentCodeCard(tournament: tournament)
                case .pending:
                    approvalNote("Waiting for an admin", "Players can see and join it after an admin approves it.",
                                 icon: "hourglass", fill: Theme.highlight)
                case .rejected:
                    approvalNote("Not approved", tournament.rejectionReason.isEmpty
                                 ? "Edit it to send it to the admin again."
                                 : "\(tournament.rejectionReason) Edit it to send it again.",
                                 icon: "xmark.circle", fill: Theme.danger.opacity(0.18))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(progressText(tournament))
                        .font(.caption.weight(.semibold))
                    GameProgressBar(value: tournament.status == .upcoming || tournament.status == .draft
                                    ? tournament.joinedProgress : tournament.roundProgress)
                }

                if tournament.roundsWithScores > 0 {
                    scores(tournament)
                } else {
                    playersPreview(tournament)
                }

                actions(tournament)
                    .padding(.top, 6)
            }
            .foregroundStyle(Theme.ink)
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .sheet(isPresented: $showCancel) {
            CancelTournamentSheet(playerCount: tournament.players.count) {
                showCancel = false
                viewModel.cancel(tournamentID)
            }
            .presentationDetents([.height(300)])
            .presentationBackground(Theme.sheet)
        }
    }

    /// Tells the host that an admin still has to decide, or said no.
    private func approvalNote(_ title: String, _ text: String, icon: String, fill: Color) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold())
                Text(text).font(.caption)
            }
        } icon: {
            Image(systemName: icon).font(.title3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .pqCard(fill: fill)
        .accessibilityElement(children: .combine)
    }

    private func progressText(_ tournament: Tournament) -> String {
        switch tournament.status {
        case .draft:    "Not published yet · \(tournament.rounds.count) rounds"
        case .upcoming: "Players joined: \(tournament.players.count) / \(tournament.maxPlayers)"
        case .live:     "Round \(tournament.currentRoundNumber) of \(tournament.rounds.count) in progress · \(tournament.players.count) players"
        case .finished: "Final standings · tie-break: fastest total time"
        }
    }

    /// The scores, one tab per round and one for the total.
    private func scores(_ tournament: Tournament) -> some View {
        let tabs = Array(0...tournament.rounds.count)
        let round: Int? = selectedTab < tournament.rounds.count ? selectedTab : nil
        let ranking = tournamentRanking(tournament, round: round).prefix(5)

        return VStack(spacing: 8) {
            GameSegmented(options: tabs, selection: $selectedTab) { index in
                index == tournament.rounds.count ? "Overall" : "Round \(index + 1)"
            }
            if let round, round >= tournament.roundsWithScores {
                Text("Round \(round + 1) has not been played yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else {
                ForEach(Array(ranking.enumerated()), id: \.element.player.id) { position, entry in
                    TournamentScoreRow(rank: position + 1, name: entry.player.name, points: entry.points,
                                       isMe: viewModel.isMe(entry.player))
                }
            }
        }
    }

    /// The players who joined.
    private func playersPreview(_ tournament: Tournament) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Players").font(.headline)
            if tournament.players.isEmpty {
                Text(tournament.status == .draft ? "Publish the tournament so players can join."
                                                 : "No players yet. Share the invite code.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                GameFlowLayout(spacing: 8) {
                    ForEach(tournament.players) { player in
                        HStack(spacing: 6) {
                            GameAvatar(name: player.name, size: 24)
                            Text(player.name).font(.caption.weight(.semibold))
                        }
                        .padding(.vertical, 4)
                        .padding(.leading, 4)
                        .padding(.trailing, 10)
                        .pqCard(shadow: false)
                    }
                }
            }
        }
    }

    /// The host's buttons, which depend on the status.
    @ViewBuilder
    private func actions(_ tournament: Tournament) -> some View {
        VStack(spacing: 10) {
            switch tournament.status {
            case _ where tournament.approval != .approved:
                editAndCancel()

            case .draft:
                Button("Publish") {
                    viewModel.publish(tournamentID)
                    banner = GameBanner(title: "Tournament published", message: "Players can join with the code now.")
                }
                .buttonStyle(.gamePrimary)
                editAndCancel()

            case .upcoming:
                Button("Start Tournament") {
                    viewModel.start(tournamentID)
                    selectedTab = 0
                    banner = GameBanner(title: "Tournament started", message: "Round 1 is live now.")
                }
                .buttonStyle(.gamePrimary)
                .disabled(tournament.players.count < 2)
                if tournament.players.count < 2 {
                    Text("At least 2 players are needed to start")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                editAndCancel()

            case .live:
                Button(tournament.isLastRound ? "Finish Last Round" : "Next Round") {
                    let wasLast = tournament.isLastRound
                    viewModel.nextRound(tournamentID)
                    if wasLast {
                        selectedTab = tournament.rounds.count
                        banner = GameBanner(title: "Tournament finished", message: "Announce the winners!")
                    } else {
                        selectedTab = tournament.playedRounds
                        banner = GameBanner(title: "Round \(tournament.currentRoundNumber) finished",
                                            message: "Round \(tournament.currentRoundNumber + 1) is live now.")
                    }
                }
                .buttonStyle(.gamePrimary)

            case .finished:
                Button("Announce Winners") {
                    viewModel.path.append(.winners(tournamentID))
                }
                .buttonStyle(.gamePrimary)
            }
        }
    }

    /// Edit and Cancel, side by side.
    private func editAndCancel() -> some View {
        HStack(spacing: 12) {
            Button("Edit") { viewModel.path.append(.edit(tournamentID)) }
                .buttonStyle(.gameSecondary)
            Button { showCancel = true } label: {
                Text("Cancel").foregroundStyle(Theme.danger)
            }
            .buttonStyle(.gameSecondary)
        }
    }
}

/// Asks the host to confirm before cancelling.
struct CancelTournamentSheet: View {
    let playerCount: Int
    var onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cancel tournament?")
                .font(.headline)
                .padding(.top, 24)
            Text("All \(playerCount) players will be notified and the invite code will stop working.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)   // show the full message
            Spacer()
            Button("Cancel tournament", action: onConfirm)
                .buttonStyle(.gameDestructive)
            Button("Keep it") { dismiss() }
                .buttonStyle(.gameSecondary)
        }
        .padding()
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Player: Tournaments list

struct TournamentListView: View {
    let viewModel: TournamentsViewModel
    @State private var filter: TournamentFilter = .upcoming
    @State private var banner: GameBanner?

    var body: some View {
        let items = viewModel.tournaments(in: filter)

        List {
            GameSegmented(options: TournamentFilter.allCases, selection: $filter) { $0.rawValue }
                .gameListRow(top: 16)

            if items.isEmpty {
                Text("No \(filter.rawValue.lowercased()) tournaments")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .gameListRow(top: 32)
            }

            ForEach(Array(items.enumerated()), id: \.element.id) { index, tournament in
                row(tournament, index: index)
                    .gameListRow()
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .gameNavBar("Tournaments")
        .gameBanner($banner)
        .onAppear {
            if let pending = viewModel.takeBanner() { banner = pending }
        }
    }

    /// One tournament in the player's list.
    private func row(_ tournament: Tournament, index: Int) -> some View {
        HStack(spacing: 12) {
            Button {
                viewModel.path.append(.details(tournament.id))
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "trophy.fill")
                        .font(.headline)
                        .foregroundStyle(index.isMultiple(of: 2) ? Color.white : Theme.navy)
                        .frame(width: 36, height: 36)
                        .background(index.isMultiple(of: 2) ? Theme.action : Theme.cyan, in: .rect(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.outline, lineWidth: 1))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(tournament.name).font(.subheadline.bold())
                        Text(tournament.status == .live ? tournament.statusText : tournament.dateText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\(tournament.players.count) / \(tournament.maxPlayers) players")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the tournament details")

            trailing(tournament)
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .pqCard()
    }

    /// "Joined", "Full", a Join button or an arrow.
    @ViewBuilder
    private func trailing(_ tournament: Tournament) -> some View {
        if viewModel.isJoined(tournament) {
            Text("Joined")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Theme.success, in: .capsule)
                .overlay(Capsule().stroke(Theme.outline, lineWidth: 1))
        } else if tournament.status != .upcoming {
            Image(systemName: "chevron.right")
                .foregroundStyle(.secondary)
        } else if tournament.isFull {
            Text("Full")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .overlay(Capsule().stroke(Color.secondary, lineWidth: 1))
        } else {
            Button {
                viewModel.join(tournament.id)
                viewModel.pendingBanner = GameBanner(title: "You joined \(tournament.name)",
                                                     message: "We will remind you before it starts.")
                viewModel.path.append(.details(tournament.id))
            } label: {
                Text("Join")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.onSelected)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .background(Theme.selected, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Join \(tournament.name)")
        }
    }
}

// MARK: - Player: Tournament details

struct TournamentDetailsView: View {
    let viewModel: TournamentsViewModel
    let tournamentID: String

    @State private var banner: GameBanner?
    @State private var showRules = false
    @State private var playing = false
    @State private var openStandingsAfterGame = false
    @State private var confirmLeave = false

    var body: some View {
        Group {
            if let tournament = viewModel.tournament(tournamentID) {
                content(tournament)
                    .gameNavBar(tournament.name)
            } else {
                ContentUnavailableView("Tournament not found", systemImage: "trophy")
            }
        }
        .gameBanner($banner)
        .onAppear {
            if let pending = viewModel.takeBanner() { banner = pending }
        }
        .sheet(isPresented: $showRules) {
            ScoringRulesSheet()
                .presentationDetents([.medium])
                .presentationBackground(Theme.sheet)
        }
        .fullScreenCover(isPresented: $playing, onDismiss: {
            if openStandingsAfterGame {
                openStandingsAfterGame = false
                viewModel.path.append(.standings(tournamentID))
            }
        }) {
            if let tournament = viewModel.tournament(tournamentID) {
                // the round reuses the Rooms game screens (Question ⇄ Live Scores → Final Results)
                NavigationStack {
                    GameFlowView(room: viewModel.roundRoom(for: tournament),
                                 myName: viewModel.myName,
                                 playAgainTitle: "View Standings",
                                 homeTitle: "Back to Tournament",
                                 onPlayAgain: {
                                     openStandingsAfterGame = true
                                     playing = false
                                 },
                                 onHome: { playing = false },
                                 onFinished: { results in
                                     viewModel.finishRound(tournamentID, results: results)
                                 },
                                 resultTitle: "ROUND DONE!")
                }
            }
        }
    }

    /// Everything a player sees about one tournament.
    private func content(_ tournament: Tournament) -> some View {
        let joined = viewModel.isJoined(tournament)

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                infoCard(tournament)

                Text("Rounds").font(.headline)

                ForEach(Array(tournament.rounds.enumerated()), id: \.element.id) { index, round in
                    roundRow(tournament, index: index, round: round)
                }

                buttons(tournament, joined: joined)
                    .padding(.top, 6)

                Button("How scoring works") { showRules = true }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .foregroundStyle(Theme.ink)
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
    }

    /// Host, date and number of players.
    private func infoCard(_ tournament: Tournament) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Hosted by \(tournament.hostName)", systemImage: "person.2")
            Label(tournament.dateText, systemImage: "calendar")
            Label("Live rounds · everyone plays together", systemImage: "bolt")
            Label("\(tournament.players.count) / \(tournament.maxPlayers) players · winner earns a badge",
                  systemImage: "trophy")
            if tournament.status != .upcoming {
                TournamentStatusBadge(tournament: tournament)
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .pqCard(fill: Theme.highlight)
    }

    /// One round: played, open now or still to come.
    private func roundRow(_ tournament: Tournament, index: Int, round: TournamentRound) -> some View {
        let played = index < tournament.playedRounds
        let isCurrent = tournament.status == .live && index == tournament.playedRounds

        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Round \(index + 1)").font(.subheadline.bold())
                Text("\(round.quiz?.title ?? "Quiz not picked yet") · \(round.quiz?.questionCount ?? 0) questions")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if played {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.success)
                    .accessibilityLabel("Played")
            } else if isCurrent {
                Text("Now")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.success, in: .capsule)
            }
        }
        .padding(12)
        .pqCard(shadow: false)
        .accessibilityElement(children: .combine)
    }

    private func waitingNote(_ text: String) -> some View {
        Label(text, systemImage: "hourglass")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .pqCard()
    }

    /// The player's buttons, which depend on the status.
    @ViewBuilder
    private func buttons(_ tournament: Tournament, joined: Bool) -> some View {
        VStack(spacing: 10) {
            switch tournament.status {
            case .finished:
                Button("View Winners") { viewModel.path.append(.winners(tournamentID)) }
                    .buttonStyle(.gamePrimary)
                Button("View Standings") { viewModel.path.append(.standings(tournamentID)) }
                    .buttonStyle(.gameSecondary)

            case .upcoming, .live, .draft:
                if joined {
                    if tournament.status == .live && !viewModel.hasPlayedCurrentRound(tournament) {
                        Button("Play Round \(tournament.currentRoundNumber)") { playing = true }
                            .buttonStyle(.gamePrimary)
                    } else if tournament.status == .live {
                        waitingNote("Round \(tournament.currentRoundNumber) done. Waiting for the host to start the next round.")
                    } else if viewModel.isOnline {
                        waitingNote("The host will start the tournament soon.")
                    } else {
                        // sample data (previews): rounds can be played before the start
                        Button("Play Round \(tournament.currentRoundNumber)") { playing = true }
                            .buttonStyle(.gamePrimary)
                    }
                    if tournament.roundsWithScores > 0 {
                        Button("View Standings") { viewModel.path.append(.standings(tournamentID)) }
                            .buttonStyle(.gameSecondary)
                    }
                    Button {
                        confirmLeave = true
                    } label: {
                        Text("Leave tournament").foregroundStyle(Theme.danger)
                    }
                    .buttonStyle(.gameSecondary)
                    .alert("Leave \(tournament.name)?", isPresented: $confirmLeave) {
                        Button("Leave", role: .destructive) {
                            viewModel.leave(tournamentID)
                            banner = GameBanner(title: "You left \(tournament.name)", style: .warning)
                        }
                        Button("Stay", role: .cancel) {}
                    } message: {
                        Text("Your scores in this tournament will be removed.")
                    }
                } else if tournament.status == .upcoming {
                    Button("Join Tournament") {
                        viewModel.join(tournamentID)
                        banner = GameBanner(title: "You joined \(tournament.name)",
                                            message: "We will remind you before it starts.")
                    }
                    .buttonStyle(.gamePrimary)
                    .disabled(tournament.isFull)
                    if tournament.isFull {
                        Text("This tournament is full")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Button("View Standings") { viewModel.path.append(.standings(tournamentID)) }
                        .buttonStyle(.gamePrimary)
                }
            }
        }
    }
}

// MARK: - Standings

struct TournamentStandingsView: View {
    let viewModel: TournamentsViewModel
    let tournamentID: String

    @State private var selectedTab = -1         // -1 = Overall
    @State private var secondsToNextRound = 300

    var body: some View {
        Group {
            if let tournament = viewModel.tournament(tournamentID) {
                content(tournament)
            } else {
                ContentUnavailableView("Tournament not found", systemImage: "trophy")
            }
        }
        .gameNavBar("Standings")
    }

    /// The ranking, one tab per played round and one for the total.
    private func content(_ tournament: Tournament) -> some View {
        let playedTabs = Array(0..<tournament.roundsWithScores) + [-1]
        let round: Int? = selectedTab >= 0 ? selectedTab : nil
        let ranking = tournamentRanking(tournament, round: round)

        return List {
            GameSegmented(options: playedTabs, selection: $selectedTab) { index in
                index < 0 ? "Overall" : "Round \(index + 1)"
            }
            .gameListRow(top: 16)

            Label(infoText(tournament), systemImage: tournament.status == .live ? "clock" : "flag.checkered")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .pqCard(fill: Theme.highlight, shadow: false)
                .gameListRow()

            ForEach(Array(ranking.enumerated()), id: \.element.player.id) { position, entry in
                TournamentScoreRow(rank: position + 1, name: entry.player.name, points: entry.points,
                                   isMe: viewModel.isMe(entry.player), showAvatar: true)
                    .gameListRow()
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .safeAreaInset(edge: .bottom) {
            Button("Back to Tournament") {
                if !viewModel.path.isEmpty { viewModel.path.removeLast() }
            }
            .buttonStyle(.gameSecondary)
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .background(Theme.background)
        }
        .task(id: tournament.status) {
            // countdown to the next round (sample data)
            while tournament.status == .live && secondsToNextRound > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                secondsToNextRound -= 1
            }
        }
    }

    /// One line that says what happens next.
    private func infoText(_ tournament: Tournament) -> String {
        switch tournament.status {
        case .live where viewModel.isOnline:
            return "Round \(tournament.currentRoundNumber) is live · scores update as players finish"
        case .live:
            let time = String(format: "%02d:%02d", secondsToNextRound / 60, secondsToNextRound % 60)
            return "Round \(tournament.currentRoundNumber) starts in \(time)"
        case .finished:
            return "Final standings · tie-break: fastest total time"
        case .upcoming, .draft:
            return "Starts \(tournament.dateText)"
        }
    }
}

// MARK: - Winners

struct TournamentWinnersView: View {
    let viewModel: TournamentsViewModel
    let tournamentID: String

    @State private var appeared = false

    var body: some View {
        Group {
            if let tournament = viewModel.tournament(tournamentID) {
                content(tournament)
            } else {
                ContentUnavailableView("Tournament not found", systemImage: "trophy")
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            withAnimation(.spring(duration: 0.6, bounce: 0.4)) { appeared = true }
        }
    }

    /// The podium and the full ranking.
    private func content(_ tournament: Tournament) -> some View {
        let ranked = tournament.ranked

        return List {
            champions(tournament, ranked: ranked)
                .gameListRow(top: 8)

            ForEach(Array(ranked.enumerated()), id: \.element.id) { position, player in
                TournamentScoreRow(rank: position + 1, name: player.name, points: player.total,
                                   isMe: viewModel.isMe(player))
                    .gameListRow()
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Button("Back to Tournaments") { viewModel.path.removeAll() }
                    .buttonStyle(.gamePrimary)
                Button("View Standings") { viewModel.path.append(.standings(tournamentID)) }
                    .buttonStyle(.gameSecondary)
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .background(Theme.background)
        }
    }

    private func champions(_ tournament: Tournament, ranked: [TournamentPlayer]) -> some View {
        WinnerCard(title: "CHAMPIONS!", prize: tournament.prize,
                   entries: ranked.map { .init(id: $0.id, name: $0.name, points: $0.total) })
            .scaleEffect(appeared ? 1 : 0.6)
            .opacity(appeared ? 1 : 0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(ranked.first.map { "Champion: \($0.name) with \($0.total) points" } ?? "No results")
    }
}

// MARK: - Tournaments flow (connects all the tournament screens)

struct TournamentsFlowView: View {
    /// Players join tournaments; hosts create and run them.
    enum Mode { case player, host }

    let mode: Mode
    /// Tells the Rooms tab when the first screen is showing (to show its picker).
    var isAtRoot: Binding<Bool>?
    @State private var viewModel: TournamentsViewModel
    @Environment(SessionStore.self) private var session: SessionStore?     // nil in previews

    init(mode: Mode, isAtRoot: Binding<Bool>? = nil) {
        self.mode = mode
        self.isAtRoot = isAtRoot
        let samples = mode == .host ? Tournament.hostedSamples : Tournament.publicSamples
        _viewModel = State(initialValue: TournamentsViewModel(tournaments: samples))
    }

    var body: some View {
        NavigationStack(path: $viewModel.path) {
            Group {
                switch mode {
                case .player: TournamentListView(viewModel: viewModel)
                case .host:   MyTournamentsView(viewModel: viewModel)
                }
            }
            .overlay {
                if viewModel.isLoading { ProgressView("Loading tournaments...") }
            }
            .navigationDestination(for: TournamentRoute.self) { route in
                destination(for: route)
            }
        }
        .task { await viewModel.connect(hostOnly: mode == .host) }
        .onChange(of: session?.user?.userRole, initial: true) { _, role in viewModel.isAdmin = role == .Admin }
        .onChange(of: viewModel.path) { _, path in
            isAtRoot?.wrappedValue = path.isEmpty
        }
        .alert("Something went wrong",
               isPresented: Binding(get: { viewModel.errorMessage != nil },
                                    set: { if !$0 { viewModel.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    /// The screen for each route.
    @ViewBuilder
    private func destination(for route: TournamentRoute) -> some View {
        switch route {
        case .create:
            CreateTournamentView { viewModel.create($0) }
        case .edit(let id):
            CreateTournamentView(editing: viewModel.tournament(id)) { viewModel.save($0) }
        case .manage(let id):
            ManageTournamentView(viewModel: viewModel, tournamentID: id)
        case .details(let id):
            TournamentDetailsView(viewModel: viewModel, tournamentID: id)
        case .standings(let id):
            TournamentStandingsView(viewModel: viewModel, tournamentID: id)
        case .winners(let id):
            TournamentWinnersView(viewModel: viewModel, tournamentID: id)
        }
    }
}

// MARK: - Previews

#Preview("Player - Tournaments") {
    TournamentsFlowView(mode: .player)
}

#Preview("Host - My Tournaments") {
    TournamentsFlowView(mode: .host)
}

#Preview("Create Tournament") {
    NavigationStack {
        CreateTournamentView()
    }
}

#Preview("Manage - live") {
    let viewModel = TournamentsViewModel(tournaments: Tournament.hostedSamples)
    return NavigationStack {
        ManageTournamentView(viewModel: viewModel, tournamentID: Tournament.hostedSamples[0].id)
    }
}

#Preview("Details") {
    let viewModel = TournamentsViewModel(tournaments: Tournament.publicSamples)
    return NavigationStack {
        TournamentDetailsView(viewModel: viewModel, tournamentID: Tournament.publicSamples[0].id)
    }
}

#Preview("Standings") {
    let viewModel = TournamentsViewModel(tournaments: Tournament.publicSamples)
    return NavigationStack {
        TournamentStandingsView(viewModel: viewModel, tournamentID: Tournament.publicSamples[3].id)
    }
}

#Preview("Winners") {
    let viewModel = TournamentsViewModel(tournaments: Tournament.hostedSamples)
    return NavigationStack {
        TournamentWinnersView(viewModel: viewModel, tournamentID: Tournament.hostedSamples[3].id)
    }
}

#Preview("Cancel sheet") {
    CancelTournamentSheet(playerCount: 12) {}
}
