//
//  NavigationBar.swift
//  PolyQuiz
//
//  The navy header with white title used on every screen in the design.
//

import SwiftUI

extension View {
    func pqNavigationBar(_ title: String) -> some View {
        self
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.navy, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }
}
