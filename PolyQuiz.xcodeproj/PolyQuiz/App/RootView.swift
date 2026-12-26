//
//  RootView.swift
//  PolyQuiz
//
//  App shell: the 5-tab bar from the designs. Replaces the Sprint 1
//  ContentView placeholder. Tabs owned by teammates are placeholders
//  until their screens are plugged in.
//

import SwiftUI

struct RootView: View {
    @Environment(AppSessionStore.self) private var session

    var body: some View {
        @Bindable var session = session

        TabView(selection: $session.selectedTab) {
            PlaceholderTab(
                tab: .home,
                message: "Home screen plugs in here."
            )
            .tabItem { Label(AppTab.home.rawValue, systemImage: AppTab.home.icon) }
            .tag(AppTab.home)

            PracticeTab()
                .tabItem { Label(AppTab.practice.rawValue, systemImage: AppTab.practice.icon) }
                .tag(AppTab.practice)

            PlaceholderTab(
                tab: .rooms,
                message: "Rooms and Tournaments plug in here."
            )
            .tabItem { Label(AppTab.rooms.rawValue, systemImage: AppTab.rooms.icon) }
            .tag(AppTab.rooms)

            PlaceholderTab(
                tab: .ranks,
                message: "Leaderboard plugs in here."
            )
            .tabItem { Label(AppTab.ranks.rawValue, systemImage: AppTab.ranks.icon) }
            .tag(AppTab.ranks)

            ProfileTab()
                .tabItem { Label(AppTab.profile.rawValue, systemImage: AppTab.profile.icon) }
                .tag(AppTab.profile)
        }
        .tint(Theme.navy)
    }
}

// MARK: - Practice tab

private struct PracticeTab: View {
    @Environment(AppSessionStore.self) private var session
    @State private var path: [PracticeRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            PracticeView(
                initialDifficulty: { session.practiceLevel(for: $0) },
                onStart: { category, difficulty, timed in
                    path.append(.session(category: category, difficulty: difficulty, timed: timed))
                }
            )
            .pqNavigationBar("Practice")
            .navigationDestination(for: PracticeRoute.self) { route in
                switch route {
                case .session(let category, let difficulty, let timed):
                    PracticeSessionScreen(
                        category: category,
                        difficulty: difficulty,
                        timed: timed
                    ) { result in
                        session.recordPractice(result)
                        // Replace the whole stack so Back from the result goes to the categories.
                        path = [.result(result)]
                    }

                case .result(let result):
                    PracticeResultView(
                        result: result,
                        onNextLevel: {
                            path = [.session(
                                category: result.category,
                                difficulty: result.nextDifficulty,
                                timed: result.timed
                            )]
                        },
                        onBack: { path = [] }
                    )
                }
            }
        }
    }
}

// MARK: - Profile tab (temporary)

/// Yusuf's Profile screen will replace this. Until then it is the way
/// to reach Level & XP and Badges from the tab bar.
private struct ProfileTab: View {
    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.Spacing.md) {
                EmptyStateView(
                    icon: AppTab.profile.icon,
                    title: "Profile",
                    message: "The Profile screen plugs in here."
                )

                NavigationLink("Level & XP") { LevelXPScreen() }
                    .buttonStyle(PQPrimaryButtonStyle())
                    .padding(.horizontal, Theme.Spacing.md)

                NavigationLink("Badges") { BadgesScreen() }
                    .buttonStyle(PQPrimaryButtonStyle())
                    .padding(.horizontal, Theme.Spacing.md)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .pqNavigationBar("Profile")
        }
    }
}

// MARK: - Placeholder

private struct PlaceholderTab: View {
    let tab: AppTab
    let message: String

    var body: some View {
        NavigationStack {
            EmptyStateView(icon: tab.icon, title: tab.rawValue, message: message)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.background)
                .pqNavigationBar(tab.rawValue)
        }
    }
}

#Preview {
    RootView()
        .environment(AppSessionStore())
}
