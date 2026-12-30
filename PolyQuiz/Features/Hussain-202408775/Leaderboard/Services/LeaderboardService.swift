import Foundation
import FirebaseFirestore

/// Everything the ranking needs from Firestore.
struct LeaderboardData {
    var players: [LeaderboardPlayer]
    var friendIDs: Set<String>
}

/// Loads the players. A protocol, so tests can use a fake one.
protocol PolyLeaderboardServicing {
    func load(for userID: String) async throws -> LeaderboardData
    func setFriend(_ friendID: String, isFriend: Bool, for userID: String) async throws
}

/// Reads every player's published points. Friends are kept as `friendIDs` on the user's own document.
final class FirestoreLeaderboardService: PolyLeaderboardServicing {
    private let users = Firestore.firestore().collection("users")

    /// Saves my own points first, then reads every player.
    func load(for userID: String) async throws -> LeaderboardData {
        // The player's own points first, so games saved before this feature count too.
        if let results = try? await ProfileService().loadResults(for: userID) {
            await PublicStatsSync.publish(results, for: userID)
        }

        let snapshot = try await withTimeout(seconds: 10) { [users] in try await users.getDocuments() }
        let players = snapshot.documents.compactMap { document -> LeaderboardPlayer? in
            // Guests who never signed up have no name.
            guard let name = document.get("name") as? String, !name.isEmpty else { return nil }
            // Banned accounts are not ranked.
            guard document.get("isSuspended") as? Bool != true else { return nil }
            return LeaderboardPlayer(id: document.documentID, name: name,
                                     score: Self.decode(document.get("leaderboard")),
                                     stats: Self.decode(document.get("publicStats")))
        }
        let own = snapshot.documents.first { $0.documentID == userID }
        return LeaderboardData(players: players, friendIDs: Set(own?.get("friendIDs") as? [String] ?? []))
    }

    func setFriend(_ friendID: String, isFriend: Bool, for userID: String) async throws {
        let change = isFriend ? FieldValue.arrayUnion([friendID]) : FieldValue.arrayRemove([friendID])
        try await withTimeout(seconds: 10) { [users] in
            try await users.document(userID).updateData(["friendIDs": change])
        }
    }

    /// Saves the player's own points. A player with private stats is removed from the leaderboard.
    static func publish(_ results: [GameResult], hidden: Bool, for userID: String) async throws {
        let value: Any = hidden ? FieldValue.delete()
                                : try Firestore.Encoder().encode(LeaderboardScore(results: results))
        // updateData replaces the whole field, so last week's categories don't stay behind.
        try await withTimeout(seconds: 10) {
            try await Firestore.firestore().collection("users").document(userID).updateData(["leaderboard": value])
        }
    }

    private static func decode<Value: Decodable>(_ value: Any?) -> Value? {
        (value as? [String: Any]).flatMap { try? Firestore.Decoder().decode(Value.self, from: $0) }
    }
}
