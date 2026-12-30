//
//  TermsOfService.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yusuf (202305253)
//  The Terms of Service and privacy summary a new user must agree to before an account is created.
//

import Foundation

/// The text of the Terms of Service.
enum TermsOfService {
    static let lastUpdated = "31 December 2026"

    /// One title with its paragraph.
    struct Section: Identifiable {
        let title: String
        let text: String
        var id: String { title }
    }

    static let sections: [Section] = [
        Section(title: "1. About PolyQuiz",
                text: "PolyQuiz is a free quiz app made by students of Bahrain Polytechnic (group S2-G2). These terms are the rules for using it. By creating an account you agree to them. If you don't agree, please don't use the app."),
        Section(title: "2. Who can use it",
                text: "PolyQuiz is made for students and young adults. If you are under 16, ask a parent or guardian before you create an account."),
        Section(title: "3. Your account",
                text: "Sign up with your own name and an email address you can open. Keep your password private and don't share your account, because you are responsible for what happens on it. Quiz Creator and Challenge Host accounts must be approved by an admin first."),
        Section(title: "4. Play fair",
                text: "Answer by yourself. Don't cheat, use bots, share answers during a live game, use several accounts to win, or try to change scores."),
        Section(title: "5. Be respectful",
                text: "Your name, profile picture, quizzes and tournaments must not be offensive, hateful, harmful or misleading. Don't pretend to be someone else, and don't share other people's private information."),
        Section(title: "6. Quizzes you create",
                text: "Your quizzes stay yours. By submitting one, you let PolyQuiz show it to other players in Practice, rooms and tournaments. Only add questions you wrote or are allowed to use, and check that the answers are correct. Admins can review, reject or remove any quiz."),
        Section(title: "7. AI questions",
                text: "Quiz Creators can write questions with the help of AI. AI can make mistakes, so check every question before you submit it. Don't type private information in the topic, because it is sent to an AI service to write the questions."),
        Section(title: "8. Points, badges and rankings",
                text: "Points, levels, badges and places on the leaderboard are only for fun. They have no money value and can't be sold or exchanged. We can correct a score that is wrong or was won unfairly."),
        Section(title: "9. Reports and bans",
                text: "You can report a player, a quiz or a question that breaks these rules. Admins check the reports and can remove content, change a role, or ban or remove an account. A banned account can't use the app until an admin unbans it."),
        Section(title: "10. Your privacy",
                text: "We keep your name, email, role, favourite categories, profile picture and game results so the app can work. They are stored with online services that run the app for us. We don't sell your information or show ads. Other players can see your name, picture, favourites and badges, and also your game stats unless you turn them off in Settings. They never see your email in the app, but admins can. Your reminder and dark mode settings stay on your device."),
        Section(title: "11. Deleting your account",
                text: "You can delete your account at any time in Settings → Delete account. This removes your profile, game results and notifications, and it can't be undone. Quizzes you published and a copy of your profile picture may stay until we remove them. Deleting the app from your device does not delete your account."),
        Section(title: "12. No guarantees",
                text: "We try to keep PolyQuiz working and its answers correct, but it is a student project. It can have mistakes, stop working for a while, or change. Please don't rely on it as your only way to study."),
        Section(title: "13. Changes to these terms",
                text: "We may update these terms as the app grows. The date at the top shows the last change, and you can always read the newest version in Settings → About → Terms of Service."),
    ]
}
