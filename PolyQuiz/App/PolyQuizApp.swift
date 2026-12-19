//
//  PolyQuizApp.swift
//  PolyQuiz
//
//  Created by BP-36-201-15 on 25/11/2026.
//

import SwiftUI

#if canImport(FirebaseCore)
import FirebaseCore
#endif

@main
struct PolyQuizApp: App {
    @State private var session: AppSessionStore

    init() {
        var configured = false
        #if canImport(FirebaseCore)
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        configured = true
        #endif
        _session = State(initialValue: AppSessionStore(isFirebaseConfigured: configured))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                // The design system is light-only (black borders and
                // shadows). Remove this once dark colours are defined.
                .preferredColorScheme(.light)
        }
    }
}
