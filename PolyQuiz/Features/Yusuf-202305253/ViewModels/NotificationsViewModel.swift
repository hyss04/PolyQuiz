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
    /// All or only unread.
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

    /// Loads the notifications once.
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

    /// Follows the notifications live while the screen is open.
    func watch(for uid: String) async {
        await load(for: uid)
        do {
            for try await updated in service.notificationsUpdates(for: uid) {
                notifications = updated
                hasLoaded = true
            }
        } catch {
            banner = Banner(kind: .error, title: "Lost connection to notifications",
                            message: "Pull down to try again.")
        }
    }

    /// Opening a notification marks it as read (on screen straight away, then in Firestore).
    func open(_ notification: AppNotification, for uid: String) async {
        guard !notification.isRead,
              let index = notifications.firstIndex(where: { $0.id == notification.id }) else { return }
        notifications[index].isRead = true
        try? await service.markRead(notification.id, for: uid)
    }

    /// Swipe to delete: gone from the screen straight away, then from Firestore.
    func delete(_ notification: AppNotification, for uid: String) async {
        notifications.removeAll { $0.id == notification.id }
        do {
            try await service.deleteNotification(notification.id, for: uid)
        } catch {
            banner = Banner(kind: .error, title: "Couldn't delete it", message: "Pull down to try again.")
        }
    }

    func markAllRead(for uid: String) async {
        let unread = notifications.filter { !$0.isRead }.map(\.id)
        for index in notifications.indices { notifications[index].isRead = true }
        try? await service.markAllRead(unread, for: uid)
    }

    /// For previews only.
    func show(_ notifications: [AppNotification]) {
        self.notifications = notifications
        hasLoaded = true
    }
}
