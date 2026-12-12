//
//  ContentView.swift
//  PolyQuiz
//
//  Created by BP-36-201-15 on 25/11/2026.
//

import SwiftUI

/// Root of the app: shows the right screen for the current login state.
/// The session is shared with every screen: `@Environment(SessionStore.self) var session`.
struct ContentView: View {
    @State private var session = SessionStore()
    /// After "Back to Log In" on the pending screen, open the Log In tab instead of Sign Up.
    @State private var welcomeMode: AuthMode = .signUp

    var body: some View {
        Group {
            switch session.state {
            case .loading:
                LoadingView()

            case .signedOut:
                WelcomeView(mode: welcomeMode)

            case .signedIn(let user) where user.status == .pending:
                AccountPendingView(
                    onBackToLogIn: {
                        welcomeMode = .logIn
                        session.logOut()
                    },
                    onContinueAsPlayer: {
                        try? await session.continueAsPlayer()
                    })

            case .signedIn(let user):
                // A new id for each account, so the next person to log in starts on a fresh
                // Home tab and never sees the previous user's screens or data.
                MainTabView()
                    .id(user.id)
            }
        }
        .environment(session)
        .animation(.default, value: session.state)
    }
}

/// Shown for a moment while Firebase checks whether someone is already logged in.
/// Same navy + logo as the launch screen (PolyQuiz-Info.plist), so there is no jump between them.
private struct LoadingView: View {
    var body: some View {
        Image(.logo)
            .resizable()
            .scaledToFit()
            .frame(width: 96, height: 96)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.navy)
            .accessibilityLabel("PolyQuiz is loading")
    }
}

/// The app after logging in: the five tabs from the Figma.
/// Practice, Rooms and Ranks are TEMPORARY placeholders until their owners' screens are ready.
enum AppTab: Hashable {
    case home, practice, rooms, ranks, profile
}

private struct MainTabView: View {
    @State private var selection: AppTab = .home

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "house", value: .home) {
                HomeView(onOpen: { selection = $0 })
            }
            Tab("Practice", systemImage: "list.bullet.rectangle", value: .practice) {
                ComingSoonView(title: "Practice", owner: "Hasan — Feature 4")
            }
            Tab("Rooms", systemImage: "door.left.hand.open", value: .rooms) {
                ComingSoonView(title: "Rooms", owner: "Jaffar — Feature 3")
            }
            Tab("Ranks", systemImage: "chart.bar", value: .ranks) {
                ComingSoonView(title: "Ranks", owner: "Hussain — Feature 5")
            }
            Tab("Profile", systemImage: "person", value: .profile) {
                ProfileView(onPlay: { selection = .practice })
            }
        }
        .tint(Color.navyLink)   // navy, cyan in dark mode
    }
}

/// TEMPORARY: placeholder for a tab whose screens another team member is building.
private struct ComingSoonView: View {
    let title: String
    let owner: String
    @Environment(SessionStore.self) private var session

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: title)
            Spacer()
            StatusMessage(icon: "hammer", iconColor: Theme.ink, fill: Theme.highlight,
                          title: title == "Home" ? "Hi, \(session.user?.name ?? "there")" : "Coming soon",
                          message: owner)
            Spacer()
        }
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity)
        .background(Theme.background)
    }
}

#Preview {
    ContentView()
        .environment(SessionStore.preview)
}
