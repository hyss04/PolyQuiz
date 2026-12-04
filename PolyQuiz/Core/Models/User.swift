//
//  File.swift
//  
//
//  Created by BP-36-201-15 on 25/11/2026.
//

import Foundation

struct User {
    let id = UUID()
    var name: String
    var email: String
    var PFP: String
    var userRole: UserRole
}

enum UserRole {
    case Player
    case QuizCreator
    case ChallengeHost
    case Admin
}
