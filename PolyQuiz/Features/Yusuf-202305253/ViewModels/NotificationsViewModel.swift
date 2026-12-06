//
//  NotificationsViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//

import Foundation
import Observation

/// State of the Notifications screen (MVVM).
@Observable
final class NotificationsViewModel {
    enum Filter: Hashable { case all, unread }

    private(set) var notifications: [AppNotification] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    var filter: Filter = .all
    var banner: Banner?

    private let service = ProfileService()

    var unreadCount: Int { notifications.filter { !$0.isRead }.count }

    var shown: [AppNotification] {
        filter == .all ? notifications : notifications.filter { !$0.isRead }
    }

    func load(for uid: String) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false; hasLoaded = true }

        do {
            notifications = try await service.loadNotifications(for: uid)
        } catch {
            banner = Banner(kind: .error, title: "Couldn't load notifications",
                            message: "Check your connection and pull down to try again.")
        }
    }

    /// Opening a notification marks it as read (on screen straight away, then in Firestore).
    func open(_ notification: AppNotification, for uid: String) async {
        guard !notification.isRead,
              let index = notifications.firstIndex(where: { $0.id == notification.id }) else { return }
        notifications[index].isRead = true
        try? await service.markRead(notification.id, for: uid)
    }

    /// For previews only.
    func show(_ notifications: [AppNotification]) {
        self.notifications = notifications
        hasLoaded = true
    }
}
