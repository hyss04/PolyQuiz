//
//  ContentView.swift
//  PolyQuiz
//
//  Created by BP-36-201-15 on 25/11/2026.
//

import SwiftUI

struct ContentView: View {
    @State private var selectedRole: UserRole = .player
    @State private var selectedTab: Int = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.Spacing.lg) {
                VStack(spacing: Theme.Spacing.xs) {
                    Image(systemName: "sparkles.tv.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(Theme.navy)

                    Text("PolyQuiz")
                        .font(.largeTitle.bold())
                        .foregroundStyle(Theme.ink)

                    Text("Sprint 1 • Core Foundation")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    Text("Active Role Preview")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)

                    Picker("Role", selection: $selectedRole) {
                        ForEach(UserRole.allCases) { role in
                            Text(role.rawValue).tag(role)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .pqCard()

                TabView(selection: $selectedTab) {
                    PlaceholderTabView(
                        title: "Home & Flow",
                        subtitle: "Base navigation ready for \(selectedRole.rawValue)"
                    )
                    .tag(0)

                    PlaceholderTabView(
                        title: "Core Modules",
                        subtitle: "Models, Theme & Shared Components initialized"
                    )
                    .tag(1)
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))
                .frame(minHeight: 180)
                .pqCard()

                Spacer(minLength: 0)
            }
            .padding(Theme.Spacing.md)
            .background(Theme.background)
            .navigationTitle("PolyQuiz")
        }
    }
}

private struct PlaceholderTabView: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.ink)

            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(Theme.Spacing.md)
    }
}
