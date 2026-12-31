//
//  Friends.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  Friends screen (Profile → Friends, Ranks → Friends) and the Add Friend button used on
//  player profiles and after a room game. State and logic are in ViewModels/FriendsStore.swift.
//

import SwiftUI

// MARK: - Friends screen

/// Search players, share my friend code, see who added me and my friends.
struct FriendsView: View {
    @Environment(FriendsStore.self) private var friends: FriendsStore?
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var opened: FriendPlayer?
    @State private var isCopied = false

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Friends", onBack: { dismiss() })

            List {
                Group {
                    searchField
                    if let friends { content(friends) }
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .contentMargins(.vertical, 14, for: .scrollContent)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .refreshable { await friends?.loadPlayers() }
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $opened) { PublicProfileView(userID: $0.id) }
        // again when someone new adds me, so their name is known
        .task(id: friends?.addedMe) { await friends?.loadPlayers() }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Search by name or friend code", text: $searchText)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .pqCard(shadow: false)
    }

    /// Search results, or my code and my lists.
    @ViewBuilder
    private func content(_ friends: FriendsStore) -> some View {
        if isSearching {
            let found = friends.search(searchText)
            if found.isEmpty, friends.hasLoadedPlayers {
                message("magnifyingglass", "No players found", "Check the name, or ask your friend for their code.")
            } else {
                ForEach(found) { row($0, status: friends.status(of: $0.id)) }
            }
        } else {
            codeCard(friends)
            if !friends.waiting.isEmpty {
                title("Added you")
                ForEach(friends.waiting) { row($0, status: .addedMe) }
            }
            if !friends.friends.isEmpty {
                title("My friends")
                ForEach(friends.friends) { row($0, status: friends.status(of: $0.id)) }
            } else if friends.hasLoadedPlayers, friends.waiting.isEmpty {
                message("person.2", "No friends yet", "Search for a player, or share your code with your friends.")
            }
        }

        if !friends.hasLoadedPlayers {
            if friends.loadFailed {
                message("wifi.exclamationmark", "Couldn't load players",
                        "Check your connection and pull down to try again.")
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 120)
            }
        }
    }

    /// My friend code, with Copy and Share.
    private func codeCard(_ friends: FriendsStore) -> some View {
        VStack(spacing: 6) {
            Text("MY FRIEND CODE")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(friends.myCode)
                .font(.system(.title, design: .rounded).weight(.heavy))
                .foregroundStyle(Theme.ink)
                .textSelection(.enabled)
            HStack(spacing: 24) {
                Button {
                    UIPasteboard.general.string = friends.myCode
                    isCopied = true
                } label: {
                    Label(isCopied ? "Copied" : "Copy", systemImage: isCopied ? "checkmark" : "doc.on.doc")
                        .frame(minHeight: 44)
                }
                ShareLink(item: "Add me on PolyQuiz! My friend code is \(friends.myCode)") {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .frame(minHeight: 44)
                }
            }
            .buttonStyle(.borderless)           // each button works on its own inside a List row
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.navyLink)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .pqCard(fill: Theme.highlight)
        .padding(.trailing, Theme.shadowOffset)
    }

    /// One player: a tap opens the profile, the button adds or removes.
    private func row(_ player: FriendPlayer, status: FriendStatus) -> some View {
        HStack(spacing: 12) {
            Button { opened = player } label: {
                HStack(spacing: 12) {
                    ProfileAvatar(initial: player.initial, photoURL: player.photoURL, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                        Text(subtitle(player, status))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens their profile")

            AddFriendButton(userID: player.id, name: player.name)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .pqCard(shadow: false)
    }

    private func subtitle(_ player: FriendPlayer, _ status: FriendStatus) -> String {
        switch status {
        case .added: "Hasn't added you back yet"
        case .addedMe: "Added you"
        case .none, .friends:
            player.games == 0 ? "Code \(player.code)"
                : "\(player.games) \(player.games == 1 ? "game" : "games") · Code \(player.code)"
        }
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(.title3.bold())
            .foregroundStyle(Theme.ink)
            .padding(.top, 10)
            .accessibilityAddTraits(.isHeader)
    }

    private func message(_ icon: String, _ title: String, _ text: String) -> some View {
        StatusMessage(icon: icon, iconColor: Theme.ink, fill: Theme.highlight, title: title, message: text)
            .padding(.top, 32)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Add Friend button

/// Adds a player, or removes them after a question. Hidden for my own account.
struct AddFriendButton: View {
    /// `small`: a chip for lists. `icon`: only the symbol, for the room results. `wide`: a full button.
    enum Style { case small, icon, wide }

    let userID: String
    let name: String
    var style = Style.small

    @Environment(FriendsStore.self) private var friends: FriendsStore?
    @State private var isSaving = false
    @State private var asksToRemove = false
    @State private var showsError = false

    var body: some View {
        if let friends, friends.userID != userID {
            let status = friends.status(of: userID)
            button(status)
                .disabled(isSaving)
                .accessibilityLabel(status.adds ? "Add \(name) as a friend" : "Remove \(name) from friends")
                .confirmationDialog("Remove \(name) from your friends?", isPresented: $asksToRemove,
                                    titleVisibility: .visible) {
                    Button("Remove Friend", role: .destructive) { save(false, in: friends) }
                }
                .alert("Your friends list wasn't changed", isPresented: $showsError) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Check your connection and try again.")
                }
        }
    }

    @ViewBuilder
    private func button(_ status: FriendStatus) -> some View {
        switch style {
        case .small:
            ChipButton(title: status.action, isSelected: status.adds) { tapped(status) }
                .accessibilityRemoveTraits(.isSelected)       // filled only to stand out
        case .icon:
            Button { tapped(status) } label: {
                Image(systemName: status.adds ? "person.badge.plus" : "person.fill.checkmark")
                    .font(.subheadline)
                    .foregroundStyle(status.adds ? Color.navyLink : Color.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        case .wide:
            if status.adds {
                Button(status == .addedMe ? "Add Back" : "Add Friend") { tapped(status) }
                    .buttonStyle(PQPrimaryButtonStyle())
            } else {
                Button("Remove Friend") { tapped(status) }
                    .buttonStyle(PQSecondaryButtonStyle())
            }
        }
    }

    private func tapped(_ status: FriendStatus) {
        guard let friends else { return }
        if status.adds { save(true, in: friends) } else { asksToRemove = true }
    }

    private func save(_ isFriend: Bool, in friends: FriendsStore) {
        isSaving = true
        Task {
            showsError = await !friends.set(userID, isFriend: isFriend)
            isSaving = false
        }
    }
}
