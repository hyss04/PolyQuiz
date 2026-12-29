//
//  PlayHub.swift
//  PolyQuiz
//
//  Feature 3 + 9: Rooms and Tournaments — Jaffar (202300694)
//  A picker at the top switches between Rooms, Tournaments and (for Challenge Hosts
//  and Admins) My Tournaments. Each part keeps its place when you switch.
//

import SwiftUI

struct PlayHubView: View {
    enum Part: String, CaseIterable, Identifiable {
        case rooms = "Rooms"
        case tournaments = "Tournaments"
        case hosting = "My Tournaments"
        var id: String { rawValue }
    }

    /// Challenge Hosts and Admins can create tournaments; players only join them.
    var canHost: Bool

    @State private var part: Part = .rooms
    @State private var roomsAtRoot = true
    @State private var tournamentsAtRoot = true
    @State private var hostingAtRoot = true

    private var parts: [Part] { canHost ? Part.allCases : [.rooms, .tournaments] }

    /// The picker only shows on the first screen, not inside a lobby or a game.
    private var showsPicker: Bool {
        switch part {
        case .rooms: roomsAtRoot
        case .tournaments: tournamentsAtRoot
        case .hosting: hostingAtRoot
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if showsPicker {
                Picker("Show", selection: $part) {
                    ForEach(parts) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
                .background(Theme.background)
            }

            // all parts stay alive, so switching never loses a lobby or a form
            ZStack {
                RoomsFlowView(isAtRoot: $roomsAtRoot)
                    .opacity(part == .rooms ? 1 : 0)
                    .disabled(part != .rooms)      // hidden parts can't be tapped or take the keyboard
                TournamentsFlowView(mode: .player, isAtRoot: $tournamentsAtRoot)
                    .opacity(part == .tournaments ? 1 : 0)
                    .disabled(part != .tournaments)
                if canHost {
                    TournamentsFlowView(mode: .host, isAtRoot: $hostingAtRoot)
                        .opacity(part == .hosting ? 1 : 0)
                        .disabled(part != .hosting)
                }
            }
        }
        .background(Theme.background)
        .animation(.default, value: showsPicker)
        .task { await QuestionBank.refresh() }
        .onChange(of: part) {
            // close the Join Room keyboard, it would stay open over the other parts
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                            to: nil, from: nil, for: nil)
        }
        .onChange(of: canHost) { _, canHost in
            if !canHost && part == .hosting { part = .rooms }
        }
    }
}

#Preview("Rooms tab - player") {
    PlayHubView(canHost: false)
}

#Preview("Rooms tab - Challenge Host") {
    PlayHubView(canHost: true)
}
