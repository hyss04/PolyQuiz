//
//  TermsOfService.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yusuf (202305253)
//  The Terms of Service and privacy summary a new user must agree to before an account is created.
//

import Foundation

enum TermsOfService {
    static let lastUpdated = "14 December 2026"

    struct Section: Identifiable {
        let title: String
        let text: String
        var id: String { title }
    }

    static let sections: [Section] = [
        Section(title: "1. About PolyQuiz",
                text: "PolyQuiz is a quiz app made by students of Bahrain Polytechnic (group S2-G2) for the Mobile Programming course. By creating an account you agree to these terms."),
        Section(title: "2. Your account",
                text: "Give your real name and an email address you can use. Keep your password private; you are responsible for what happens on your account. Quiz Creator and Challenge Host accounts are checked by an admin before they can be used."),
        Section(title: "3. Play fair",
                text: "Don't cheat, use bots, share answers during live games or try to change scores. Accounts that break these rules can be suspended or removed."),
        Section(title: "4. Be respectful",
                text: "Your name, profile picture and anything you write must not be offensive, hateful or harmful. Don't use someone else's name or photo."),
        Section(title: "5. Quizzes you create",
                text: "Questions you add must be your own work and correct to the best of your knowledge. Admins can reject or remove quizzes that break these terms."),
        Section(title: "6. Your data (privacy)",
                text: "We store your name, email, role, favourite categories, profile picture and game results so the app can work. Accounts and data are kept in Google Firebase; profile pictures are kept on Cloudinary. Other players can see your name, photo, favourites, badges and (unless you turn it off in Settings) your game stats — never your email. Settings such as reminders and dark mode stay on your phone."),
        Section(title: "7. Deleting your account",
                text: "You can delete your account at any time in Settings → Delete account. This removes your profile, game results and notifications. A copy of your profile picture may stay on Cloudinary for a while."),
        Section(title: "8. Changes",
                text: "These terms may change as the app grows. We will show the new terms in the app if they change in an important way."),
    ]
}
