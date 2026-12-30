//
//  PolyQuizApp.swift
//  PolyQuiz
//
//  Created by BP-36-201-15 on 25/11/2026.
//

import SwiftUI

#if canImport(FirebaseCore)
import FirebaseAppCheck
import FirebaseCore
#endif

/// The app starts here; Firebase is set up first.
@main
struct PolyQuizApp: App {
    init() {
        #if canImport(FirebaseCore)
        if FirebaseApp.app() == nil {
            #if DEBUG
            // Firebase AI Logic only answers registered devices. While developing, each device prints a
            // debug token that has to be added in the Firebase console (App Check > Manage debug tokens).
            AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
            #endif
            FirebaseApp.configure()
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
