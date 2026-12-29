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
    /// Light / dark mode from Settings (Automatic = follow the iPhone). Applies to every screen,
    /// including Sign Up / Log In, sheets and alerts.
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
                // A new id for each account, so the next person to log in starts on a fresh
                // Home tab and never sees the previous user's screens or data.
                MainTabView()
                    .id(user.id)
            }
        }
        .environment(session)
        .animation(.default, value: session.state)
        // Set on the window (not `.preferredColorScheme`) so the status bar keeps adapting to what is
        // behind it: white over the navy headers, black over the light Sign Up screen.
        .onChange(of: appearance, initial: true) { _, value in
            AppAppearance(rawValue: value)?.apply()
        }
    }
}

extension AppAppearance {
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .automatic: .unspecified      // follow the iPhone
        case .light: .light
        case .dark: .dark
        }
    }

    /// Applies the choice to every window of the app (sheets and alerts included).
    @MainActor func apply() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = interfaceStyle }
        }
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

/// The app after logging in: the five tabs from the Figma, with Admin in place of Ranks for Admin accounts.
/// Practice, Ranks and Admin are TEMPORARY placeholders until their owners' screens are ready.
enum AppTab: Hashable {
    case home, practice, rooms, ranks, profile, admin
}

private struct MainTabView: View {
    @State private var selection: AppTab = .home
    /// The category Practice should open, set by Home and Profile buttons.
    @State private var practiceRequest: PracticeRequest?
    @Environment(SessionStore.self) private var session

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "house", value: .home) {
                HomeView(onOpen: { selection = $0 }, onPractice: openPractice)
            }
            Tab("Practice", systemImage: "list.bullet.rectangle", value: .practice) {
                // Hasan's Practice goes here and takes `$practiceRequest` (see PracticeRequest.swift).
                ComingSoonView(title: "Practice", owner: "Hasan — Feature 4", detail: practiceRequest?.category)
            }
            Tab("Rooms", systemImage: "door.left.hand.open", value: .rooms) {
                // Jaffar's Rooms (Feature 3) and Tournaments (Feature 9)
                PlayHubView(canHost: [.ChallengeHost, .Admin].contains(session.user?.userRole))
            }
            // The iPhone tab bar fits 5 tabs, so admins get Admin in place of Ranks.
            // Mohammed's Admin Question Review (Feature 10) goes here.
            if session.user?.userRole == .Admin {
                Tab("Admin", systemImage: "checkmark.shield", value: .admin) {
                    ComingSoonView(title: "Admin", owner: "Mohammed — Feature 10")
                }
            } else {
                Tab("Ranks", systemImage: "chart.bar", value: .ranks) {
                    ComingSoonView(title: "Ranks", owner: "Hussain — Feature 5")
                }
            }
            Tab("Profile", systemImage: "person", value: .profile) {
                ProfileView(onPlay: openPractice)
            }
        }
        .tint(Color.navyLink)   // navy, cyan in dark mode
    }

    private func openPractice(_ request: PracticeRequest?) {
        practiceRequest = request
        selection = .practice
    }
}

/// TEMPORARY: placeholder for a tab whose screens another team member is building.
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
