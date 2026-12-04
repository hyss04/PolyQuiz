//
//  ContentView.swift
//  PolyQuiz
//
//  Created by BP-36-201-15 on 25/11/2026.
//

import SwiftUI

/// Root of the app. For now it opens the Welcome (Sign Up / Log In) screen;
/// once login works it will switch between Welcome and the main tabs.
struct ContentView: View {
    var body: some View {
        WelcomeView()
    }
}

#Preview {
    ContentView()
}
