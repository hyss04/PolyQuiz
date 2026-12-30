//
//  ContentView.swift
//  PolyQuiz
//
//  Created by BP-36-201-15 on 25/11/2026.
//

import SwiftUI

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
                MainTabView()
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

/// The app after logging in: the five tabs from the Figma, with Admin in place of Ranks for Admin accounts.
/// Admin is a TEMPORARY placeholder until its owner's screens are ready.
enum AppTab: Hashable {
    case home, practice, rooms, ranks, profile, admin
}

private struct MainTabView: View {
    /// Practice, badges and XP state. Its `selectedTab` drives the tab bar, so badge buttons can switch tabs.
    @State private var practice = AppSessionStore()
    /// The category Practice should open, set by Home and Profile buttons.
    @State private var practiceRequest: PracticeRequest?
    @State private var showsAIGenerator = false
    @Environment(SessionStore.self) private var session

    var body: some View {
        TabView(selection: $practice.selectedTab) {
            Tab("Home", systemImage: "house", value: .home) {
                HomeView(onOpen: { practice.selectedTab = $0 }, onPractice: openPractice)
                    .safeAreaInset(edge: .bottom) {
                        if canCreateQuizzes {
                            Button("Generate Quiz with AI", systemImage: "sparkles") { showsAIGenerator = true }
                                .buttonStyle(PrimaryButtonStyle())
                                .padding(.horizontal, 20)
                                .padding(.bottom, 8)
                        }
                    }
            }
            Tab("Practice", systemImage: "list.bullet.rectangle", value: .practice) {
                PracticeTab(request: $practiceRequest)
            }
            Tab("Rooms", systemImage: "door.left.hand.open", value: .rooms) {
                // Jaffar's Rooms (Feature 3) and Tournaments (Feature 9)
                PlayHubView(canHost: [.ChallengeHost, .Admin].contains(session.user?.userRole))
            }
            if session.user?.userRole == .Admin {
                Tab("Admin", systemImage: "checkmark.shield", value: .admin) {
                    NavigationStack {
                        ReviewDashboardView(onLogout: { session.logOut() })
                    }
                }
            } else {
                Tab("Ranks", systemImage: "chart.bar", value: .ranks) {
                    PolyLeaderboardView()
                }
            }
            Tab("Profile", systemImage: "person", value: .profile) {
                ProfileView(onPlay: openPractice)
            }
        }
        .tint(Color.navyLink)   // navy, cyan in dark mode
        .environment(practice)
        .onAppear { if let id = session.user?.id { practice.restore(for: id) } }
        .fullScreenCover(isPresented: $showsAIGenerator) { PolyAIGeneratorView() }
    }

    /// Only Quiz Creators can save quizzes; admins review them.
    private var canCreateQuizzes: Bool {
        session.user?.userRole == .QuizCreator
    }

    private func openPractice(_ request: PracticeRequest?) {
        practiceRequest = request
        practice.selectedTab = .practice
    }
}

private struct ComingSoonView: View {
    let title: String
    let owner: String
    var detail: String?
    @Environment(SessionStore.self) private var session

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: title)
            Spacer()
            StatusMessage(icon: "hammer", iconColor: Theme.ink, fill: Theme.highlight,
                          title: title == "Home" ? "Hi, \(session.user?.name ?? "there")" : "Coming soon",
                          message: [detail, owner].compactMap(\.self).joined(separator: "\n"))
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
