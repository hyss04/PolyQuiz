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
                SignedInPlaceholderView(user: user)
            }
        }
        .environment(session)
        .animation(.default, value: session.state)
    }
}

/// Shown for a moment while Firebase checks whether someone is already logged in.
private struct LoadingView: View {
    var body: some View {
        Image(.logo)
            .resizable()
            .scaledToFit()
            .frame(width: 96, height: 96)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .accessibilityLabel("PolyQuiz is loading")
    }
}

/// TEMPORARY: stands in for the Home screen until it is built.
private struct SignedInPlaceholderView: View {
    let user: User
    @Environment(SessionStore.self) private var session

    var body: some View {
        VStack(spacing: 16) {
            Text(user.initial)
                .font(.largeTitle.bold())
                .foregroundStyle(Theme.navy)
                .frame(width: 80, height: 80)
                .background(Theme.highlight, in: .circle)
                .overlay(Circle().stroke(Theme.ink, lineWidth: Theme.border))

            Text("Hi, \(user.name)")
                .font(.title2.bold())
            Text("\(user.email) · \(user.userRole.title)")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button("Log Out") { session.logOut() }
                .buttonStyle(SecondaryButtonStyle())
                .frame(maxWidth: 320)
                .padding(.top, 12)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }
}

#Preview {
    ContentView()
        .environment(SessionStore.preview)
}
