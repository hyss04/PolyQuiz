//
//  AppEnvironment.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 05/12/2026.
//

import Foundation
import Observation

@Observable
final class AppSessionStore {
    var currentUser: PolyUser? = PolyUser.sampleUsers.first
    var selectedRole: UserRole = .player
    var isFirebaseConfigured: Bool = false

    func setRole(_ role: UserRole) {
        selectedRole = role
        currentUser?.role = role
    }
}
