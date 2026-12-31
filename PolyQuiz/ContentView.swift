//
//  ContentView.swift
//  PolyQuiz
//
//  Created by BP-36-201-15 on 25/11/2026.
//

import SwiftUI

/// First view of the app: shows log in, the banned or pending screen, or the tabs.
struct ContentView: View {
    @State private var session = SessionStore()
    @State private var welcomeMode: AuthMode = .signUp
    @AppStorage(AppPreferences.appearanceKey) private var appearance = AppAppearance.automatic.rawValue

    var body: some View {
        Group {
            switch session.state {
            case .loading:
                LoadingView()

            case .signedOut:
                WelcomeView(mode: welcomeMode)

            case .signedIn(let user) where user.isBanned:
                AccountBannedView(onLogOut: {
                    welcomeMode = .logIn
                    session.logOut()
                })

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
                MainTabView(userID: user.id)
                    .id(user.id)
            }
        }
        .environment(session)
        .animation(.default, value: session.state)
        .onChange(of: appearance, initial: true) { _, value in
            AppAppearance(rawValue: value)?.apply()
        }
    }
}

extension AppAppearance {
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .automatic: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }

    @MainActor func apply() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = interfaceStyle }
        }
    }
}

/// Logo shown while the app checks who is logged in.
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

/// The app after logging in: the five tabs from the Figma, the same for every role.
/// Admins open their dashboard from Home.
enum AppTab: Hashable {
    case home, practice, rooms, ranks, profile
}

/// The five tabs, the same for every role.
private struct MainTabView: View {
    /// Practice, badges and XP state. Its `selectedTab` drives the tab bar, so badge buttons can switch tabs.
    @State private var practice = AppSessionStore()
    /// The category Practice should open, set by Home and Profile buttons.
    @State private var practiceRequest: PracticeRequest?
    /// My friends, used by Profile, Rooms and Ranks.
    @State private var friends: FriendsStore
    @Environment(SessionStore.self) private var session

    init(userID: String) {
        _friends = State(initialValue: FriendsStore(userID: userID))
    }

    var body: some View {
        TabView(selection: $practice.selectedTab) {
            Tab("Home", systemImage: "house", value: .home) {
                HomeView(onOpen: { practice.selectedTab = $0 },
                         onPlayHub: { request in
                             practice.playRequest = request
                             practice.selectedTab = .rooms
                         },
                         onPractice: openPractice)
            }
            Tab("Practice", systemImage: "list.bullet.rectangle", value: .practice) {
                PracticeTab(request: $practiceRequest)
            }
            Tab("Rooms", systemImage: "door.left.hand.open", value: .rooms) {
                // Jaffar's Rooms (Feature 3) and Tournaments (Feature 9)
                PlayHubView(canHost: session.user?.userRole.canHostTournaments == true, request: $practice.playRequest)
            }
            Tab("Ranks", systemImage: "chart.bar", value: .ranks) {
                PolyLeaderboardView()
            }
            Tab("Profile", systemImage: "person", value: .profile) {
                ProfileView(onPlay: openPractice)
            }
        }
        .tint(Color.navyLink)   // navy, cyan in dark mode
        .environment(practice)
        .environment(friends)
        .onAppear { if let id = session.user?.id { practice.restore(for: id) } }
        .task { await watchBadges() }
        .task { await QuestionEdits.refresh() }
        .task { await friends.watchMine() }
        .task { await friends.watchAddedMe() }
    }

    /// Badge progress follows the player's saved games, live, whichever tab is open.
    private func watchBadges() async {
        guard let id = session.user?.id else { return }
        practice.restore(for: id)
        do {
            for try await results in ProfileService().resultsUpdates(for: id) {
                practice.updateBadges(from: results)
            }
        } catch {}      // badges keep their last progress
    }

    private func openPractice(_ request: PracticeRequest?) {
        practiceRequest = request
        practice.selectedTab = .practice
    }
}

#Preview {
    ContentView()
        .environment(SessionStore.preview)
}
