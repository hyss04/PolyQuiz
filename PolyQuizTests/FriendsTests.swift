//
//  FriendsTests.swift
//  PolyQuizTests — Yusuf (202305253)
//
//  Adding, finding and removing friends.
//

import Foundation
import Testing
@testable import PolyQuiz

@MainActor
struct FriendsTests {
    /// Stands in for Firestore.
    private final class FakeService: FriendsServicing {
        var mine: Set<String> = []
        var others: Set<String> = []
        var fails = false
        var saved: [String] = []

        private func once(_ ids: Set<String>) -> AsyncThrowingStream<Set<String>, Error> {
            AsyncThrowingStream { $0.yield(ids); $0.finish() }
        }
        func addedByMe(_ uid: String) -> AsyncThrowingStream<Set<String>, Error> { once(mine) }
        func addedMe(_ uid: String) -> AsyncThrowingStream<Set<String>, Error> { once(others) }
        func players() async throws -> [FriendPlayer] {
            if fails { throw URLError(.notConnectedToInternet) }
            return [FriendPlayer(id: "sara5678xyz", name: "Sara"), FriendPlayer(id: "me", name: "Yusuf"),
                    FriendPlayer(id: "noor5678xyz", name: "Noor"), FriendPlayer(id: "ali45678xyz", name: "Ali"),
                    FriendPlayer(id: "yus45678xyz", name: "Yusuf")]
        }
        func setFriend(_ friendID: String, isFriend: Bool, for uid: String) async throws {
            if fails { throw URLError(.notConnectedToInternet) }
            saved.append("\(uid) \(isFriend ? "+" : "-") \(friendID)")
        }
    }

    private func loadedStore(_ service: FakeService) async -> FriendsStore {
        let store = FriendsStore(userID: "me", service: service)
        await store.watchMine()
        await store.watchAddedMe()
        await store.loadPlayers()
        return store
    }

    @Test("The status depends on who added whom")
    func statuses() async {
        let service = FakeService()
        service.mine = ["sara5678xyz", "ali45678xyz"]
        service.others = ["sara5678xyz", "noor5678xyz"]
        let store = await loadedStore(service)
        #expect(store.status(of: "sara5678xyz") == .friends)
        #expect(store.status(of: "ali45678xyz") == .added)
        #expect(store.status(of: "noor5678xyz") == .addedMe)
        #expect(store.status(of: "yus45678xyz") == .none)
        #expect(store.friends.map(\.name) == ["Ali", "Sara"])
        #expect(store.waiting.map(\.name) == ["Noor"])
    }

    @Test("Players are found by name or friend code, and never myself")
    func search() async {
        let store = await loadedStore(FakeService())
        #expect(store.search("  sAr ").map(\.name) == ["Sara"])
        #expect(store.search("noor5678").map(\.name) == ["Noor"])
        #expect(store.search("NOOR5678").map(\.name) == ["Noor"])
        #expect(store.search("yusuf").map(\.id) == ["yus45678xyz"])
        #expect(store.search("nobody").isEmpty)
        #expect(store.search("   ").isEmpty)
        #expect(FriendPlayer.code(for: "aBcD1234efgh") == "ABCD1234")
    }

    @Test("Adding back makes a friend, and removing takes them off my list")
    func addAndRemove() async {
        let service = FakeService()
        service.others = ["noor5678xyz"]
        let store = await loadedStore(service)
        #expect(await store.set("noor5678xyz", isFriend: true))
        #expect(store.status(of: "noor5678xyz") == .friends && store.waiting.isEmpty)
        #expect(await store.set("noor5678xyz", isFriend: false))
        #expect(store.status(of: "noor5678xyz") == .addedMe && store.friends.isEmpty)
        #expect(service.saved == ["me + noor5678xyz", "me - noor5678xyz"])
        #expect(await store.set("me", isFriend: true) == false)      // not myself
    }

    @Test("Without a connection nothing changes")
    func offline() async {
        let service = FakeService()
        let store = await loadedStore(service)
        service.fails = true
        #expect(await store.set("ali45678xyz", isFriend: true) == false)
        #expect(store.ids.isEmpty)
        await store.loadPlayers()
        #expect(store.loadFailed && store.players.count == 5)
    }
}
