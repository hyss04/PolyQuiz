//
//  ContentView.swift
//  PolyQuiz
//
//  Created by BP-36-201-15 on 25/11/2026.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        // Sprint 2: opens my two features in tabs.
        // The team's real Home / tab bar will replace this later.
        TabView {
            Tab("Rooms", systemImage: "person.3.fill") {
                RoomsFlowView()
            }
            Tab("Tournaments", systemImage: "trophy.fill") {
                TournamentsFlowView(mode: .player)
            }
            Tab("My Tournaments", systemImage: "list.bullet.clipboard") {
                TournamentsFlowView(mode: .host)
            }
        }
    }
}

#Preview {
    ContentView()
}
