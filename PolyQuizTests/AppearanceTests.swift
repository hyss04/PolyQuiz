//
//  AppearanceTests.swift
//  PolyQuizTests — Yusuf (202305253)
//  The Dark mode setting (Automatic / Light / Dark) in Settings.
//

import Foundation
import Testing
import UIKit
@testable import PolyQuiz

struct AppearanceTests {
    @Test func defaultsToAutomaticAndReadsTheSavedChoice() throws {
        let defaults = try #require(UserDefaults(suiteName: "AppearanceTests"))
        defaults.removePersistentDomain(forName: "AppearanceTests")
        #expect(AppAppearance.saved(in: defaults) == .automatic)

        defaults.set("Dark", forKey: AppPreferences.appearanceKey)
        #expect(AppAppearance.saved(in: defaults) == .dark)

        defaults.set("Purple", forKey: AppPreferences.appearanceKey)       // unknown value → Automatic
        #expect(AppAppearance.saved(in: defaults) == .automatic)
    }

    @Test func automaticLeavesTheChoiceToTheIPhone() {
        #expect(AppAppearance.automatic.interfaceStyle == .unspecified)
        #expect(AppAppearance.light.interfaceStyle == .light)
        #expect(AppAppearance.dark.interfaceStyle == .dark)
    }
}
