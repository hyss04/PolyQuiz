//
//  AIGenerator.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import SwiftUI

struct AIGeneratorView: View {
    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.Spacing.md) {
                EmptyStateView(
                    icon: "sparkles",
                    title: "AI Question Generator",
                    message: "Sprint 1 • Initial module placeholder ready for upcoming sprints."
                )
                .pqCard()
            }
            .padding(Theme.Spacing.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .navigationTitle("Generate with AI")
        }
    }
}

#Preview {
    AIGeneratorView()
}
