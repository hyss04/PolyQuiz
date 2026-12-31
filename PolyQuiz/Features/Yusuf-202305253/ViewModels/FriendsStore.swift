//
//  FriendsStore.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  Who my friends are, and adding or removing them. Shared by Profile, Rooms and Ranks.
//
//  Each player keeps the ids they added in `friendIDs` on their own users/{uid} document
//  (the same field the leaderboard's Friends tab reads). Nobody can write on someone else's
//  document, so "X added you" is found by asking which players have MY id in their list.
//  When both players added each other, they are friends.
//

import FirebaseFirestore
import Foundation
import Observation

/// A player as the Friends screen shows them (never the email).
struct FriendPlayer: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    var photoURL: String? = nil
    var games = 0

    var initial: String { name.first.map { String($0).uppercased() } ?? "?" }
    var code: String { Self.code(for: id) }

    /// Short code to share, because two players can have the same name.
    static func code(for id: String) -> String { String(id.prefix(8)).uppercased() }
}

/// How another player and I are connected.
enum FriendStatus: Equatable {
    case none           // nobody added the other
    case added          // I added them
    case addedMe        // they added me
    case friends        // both

    /// Text on the button.
    var action: String {
        switch self {
        case .none: "Add"
        case .added: "Added"
        case .addedMe: "Add Back"
        case .friends: "Friends"
        }
    }

    /// true when a tap adds the player, false when it removes them.
    var adds: Bool { self == .none || self == .addedMe }
}

/// Reads and writes friends. A protocol, so tests can use a fake one.
protocol FriendsServicing {
    /// The players I added, live.
    func addedByMe(_ uid: String) -> AsyncThrowingStream<Set<String>, Error>
    /// The players who added me, live.
    func addedMe(_ uid: String) -> AsyncThrowingStream<Set<String>, Error>
    /// Every player that can be found in the search.
    func players() async throws -> [FriendPlayer]
    func setFriend(_ friendID: String, isFriend: Bool, for uid: String) async throws
}

/// Friends in Firestore.
struct FirestoreFriendsService: FriendsServicing {
    private var users: CollectionReference { Firestore.firestore().collection("users") }

    func addedByMe(_ uid: String) -> AsyncThrowingStream<Set<String>, Error> {
        AsyncThrowingStream { continuation in
            let listener = users.document(uid).addSnapshotListener { snapshot, error in
                if let error {
                    continuation.finish(throwing: error)
                } else if let snapshot {
                    continuation.yield(Set(snapshot.get("friendIDs") as? [String] ?? []))
                }
            }
            continuation.onTermination = { _ in listener.remove() }
        }
    }

    func addedMe(_ uid: String) -> AsyncThrowingStream<Set<String>, Error> {
        AsyncThrowingStream { continuation in
            let query = users.whereField("friendIDs", arrayContains: uid)
            let listener = query.addSnapshotListener { snapshot, error in
                if let error {
                    continuation.finish(throwing: error)
                } else if let snapshot {
                    continuation.yield(Set(snapshot.documents.filter { Self.canBeFound($0) }.map(\.documentID)))
                }
            }
            continuation.onTermination = { _ in listener.remove() }
        }
    }

    func players() async throws -> [FriendPlayer] {
        let snapshot = try await withTimeout(seconds: 10) { try await users.getDocuments() }
        return snapshot.documents.compactMap { document in
            guard Self.canBeFound(document), let name = document.get("name") as? String else { return nil }
            let stats = document.get("publicStats") as? [String: Any]
            let isHidden = stats?["hidden"] as? Bool == true
            return FriendPlayer(id: document.documentID, name: name, photoURL: document.get("PFP") as? String,
                                games: isHidden ? 0 : stats?["games"] as? Int ?? 0)
        }
    }

    /// The same rule as the leaderboard: no guests without a name and no banned accounts.
    private static func canBeFound(_ document: DocumentSnapshot) -> Bool {
        (document.get("name") as? String)?.isEmpty == false && document.get("isSuspended") as? Bool != true
    }

    func setFriend(_ friendID: String, isFriend: Bool, for uid: String) async throws {
        try await FirestoreLeaderboardService().setFriend(friendID, isFriend: isFriend, for: uid)
    }
}

/// My friends, shared by every tab through `.environment`.
@Observable
final class FriendsStore {
    /// The players I added.
    private(set) var ids: Set<String> = []
    /// The players who added me.
    private(set) var addedMe: Set<String> = []
    private(set) var players: [FriendPlayer] = []
    private(set) var hasLoadedPlayers = false
    private(set) var loadFailed = false

    let userID: String
    private let service: FriendsServicing

    init(userID: String, service: FriendsServicing = FirestoreFriendsService()) {
        self.userID = userID
        self.service = service
    }

    var myCode: String { FriendPlayer.code(for: userID) }

    func status(of id: String) -> FriendStatus {
        switch (ids.contains(id), addedMe.contains(id)) {
        case (true, true): .friends
        case (true, false): .added
        case (false, true): .addedMe
        case (false, false): .none
        }
    }

    /// Players who added me and wait for me to add them back.
    var waiting: [FriendPlayer] { players(where: { $0 == .addedMe }) }

    /// Everyone I added.
    var friends: [FriendPlayer] { players(where: { !$0.adds }) }

    private func players(where matches: (FriendStatus) -> Bool) -> [FriendPlayer] {
        players.filter { $0.id != userID && matches(status(of: $0.id)) }
    }

    /// Players whose name contains the text, or whose friend code is exactly the text.
    func search(_ text: String) -> [FriendPlayer] {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return players.filter {
            $0.id != userID && ($0.name.localizedStandardContains(query) || $0.code == query.uppercased())
        }
    }

    // MARK: Firestore

    /// Follows the players I added until the task is cancelled.
    func watchMine() async {
        do { for try await latest in service.addedByMe(userID) { ids = latest } } catch {}   // keeps the last list
    }

    /// Follows the players who added me until the task is cancelled.
    func watchAddedMe() async {
        do { for try await latest in service.addedMe(userID) { addedMe = latest } } catch {}
    }

    /// Reads the players, for names, photos and the search.
    func loadPlayers() async {
        do {
            players = try await service.players()
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            hasLoadedPlayers = true
            loadFailed = false
        } catch is CancellationError {
            return
        } catch {
            loadFailed = true           // players already on screen stay there
        }
    }

    /// Adds or removes a player. Returns false when it could not be saved.
    func set(_ id: String, isFriend: Bool) async -> Bool {
        guard id != userID else { return false }
        do {
            try await service.setFriend(id, isFriend: isFriend, for: userID)
            if isFriend { ids.insert(id) } else { ids.remove(id) }
            return true
        } catch {
            return false
        }
    }
}
