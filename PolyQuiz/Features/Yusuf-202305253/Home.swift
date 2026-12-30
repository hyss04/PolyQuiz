//
//  Home.swift
//  PolyQuiz
//
//  Home screen (Figma 2:196) — Yusuf (202305253)
//  The first tab after logging in: greeting, daily challenge + streak, rooms, categories and
//  tournaments. Buttons open the teammates' tabs: Practice through `onPractice` (with the chosen
//  category), the others through `onOpen`.
//

import SwiftUI

enum HomeRoute: Hashable {
    case notifications
}

/// Pages opened by the role buttons on Home (Quiz Creators and Admins only).
enum HomeRolePage: String, Identifiable {
    case quizCreator, adminControls
    var id: String { rawValue }
}

struct HomeView: View {
    /// Switches to another tab (Rooms, Profile).
    var onOpen: (AppTab) -> Void = { _ in }
    /// Opens Practice on a category (Play now, category tiles).
    var onPractice: (PracticeRequest) -> Void = { _ in }

    @Environment(SessionStore.self) private var session
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel = HomeViewModel()
    @State private var path: [HomeRoute] = []
    @State private var rolePage: HomeRolePage?

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                if let user = session.user {
                    HomeHeader(user: user, unreadCount: viewModel.unreadCount,
                               onProfile: { onOpen(.profile) })
                }

                ScrollView {
                    if let user = session.user {
                        content(for: user)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 24)
                            .frame(maxWidth: horizontalSizeClass == .regular ? 760 : 600)
                            .frame(maxWidth: .infinity)
                    }
                }
                .refreshable { await reload() }
                .bannerOverlay($viewModel.banner)
            }
            .background(Theme.background)
            .toolbar(.hidden, for: .navigationBar)
            // Live: the streak and the red dot update by themselves while Home is open.
            .task(id: session.user?.id) {
                ReminderService.shared.activate()
                if let user = session.user {
                    await viewModel.load(for: user)          // adds the demo games if needed
                    await viewModel.watchResults(for: user)
                }
            }
            .task(id: session.user?.id) {
                if let uid = session.user?.id { await viewModel.watchNotifications(for: uid) }
            }
            // New favourites change the daily category: update the widget and the reminders.
            .onChange(of: session.user?.favouriteCategories) {
                guard let user = session.user, viewModel.hasLoaded else { return }
                WidgetBridge.update(for: user, results: viewModel.results)
                Task {
                    await ReminderService.shared.reschedule(results: viewModel.results,
                                                            favourites: user.favouriteCategories)
                }
            }
            .navigationDestination(for: HomeRoute.self) { _ in NotificationsView() }
            .fullScreenCover(item: $rolePage) { page in
                NavigationStack {
                    Group {
                        switch page {
                        case .quizCreator:
                            MyQuizzesView()
                        case .adminControls:
                            ReviewDashboardView(onLogout: {
                                rolePage = nil
                                session.logOut()
                            })
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Close", systemImage: "xmark") { rolePage = nil }
                                .tint(.white)
                        }
                    }
                }
            }
        }
    }

    private func reload() async {
        if let user = session.user { await viewModel.load(for: user) }
    }

    private func content(for user: User) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            DailyChallengeCard(
                category: HomeViewModel.dailyCategory(favourites: user.favouriteCategories),
                subtitle: viewModel.challengeSubtitle,
                isDone: viewModel.hasPlayedToday,
                onPlay: {
                    onPractice(.dailyChallenge(favourites: user.favouriteCategories,
                                               hasPlayedToday: viewModel.hasPlayedToday))
                })
                .redacted(reason: viewModel.hasLoaded ? [] : .placeholder)

            HStack(spacing: 14) {
                Button("Join Room") { onOpen(.rooms) }
                    .buttonStyle(SecondaryButtonStyle())
                Button("Create Room") { onOpen(.rooms) }
                    .buttonStyle(PrimaryButtonStyle())
            }

            // Players and Challenge Hosts don't see these.
            if user.userRole == .QuizCreator {
                Button("Quiz Creator") { rolePage = .quizCreator }
                    .buttonStyle(SecondaryButtonStyle())
            }
            if user.userRole == .Admin {
                Button("Admin Controls") { rolePage = .adminControls }
                    .buttonStyle(PrimaryButtonStyle())
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Categories")
                    .font(.title3.bold())
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                // Wider tiles at the largest text sizes so category names are not cut (HIG: Dynamic Type).
                LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 150 : 76),
                                             spacing: 10)], spacing: 10) {
                    ForEach(QuizCategory.all, id: \.self) { category in
                        CategoryTile(title: category) { onPractice(.category(category)) }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Live Tournaments")
                    .font(.title3.bold())
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                NoTournamentsCard { onOpen(.rooms) }
            }
        }
    }
}

// MARK: - Header

/// Figma 2:196 header: greeting on the left, bell (with a red dot) and avatar on the right.
private struct HomeHeader: View {
    let user: User
    let unreadCount: Int
    let onProfile: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(HomeViewModel.greeting(for: user.name))
                    .font(.title2.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                // At the largest text sizes the header would fill half the screen, so the extra line is left out.
                if !dynamicTypeSize.isAccessibilitySize {
                    Text("Ready for a challenge?")
                        .font(.subheadline)
                        .opacity(0.85)
                }
            }
            Spacer(minLength: 8)

            NavigationLink(value: HomeRoute.notifications) {
                Image(systemName: "bell")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .overlay(alignment: .topTrailing) {
                        if unreadCount > 0 {
                            Circle()
                                .fill(Theme.danger)
                                .frame(width: 10, height: 10)
                                .overlay(Circle().stroke(Theme.navy, lineWidth: 2))
                                .offset(x: -9, y: 9)
                        }
                    }
                    .contentShape(.rect)
            }
            .accessibilityLabel("Notifications")
            .accessibilityValue(unreadCount > 0 ? "\(unreadCount) unread" : "")

            Button(action: onProfile) {
                ProfileAvatar(initial: user.initial, photoURL: user.PFP, size: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Theme.navy.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) {
            Theme.cyan.frame(height: 4)
        }
    }
}

// MARK: - Cards

/// Light-cyan card with today's category, the streak and Play now.
private struct DailyChallengeCard: View {
    let category: String
    let subtitle: String
    let isDone: Bool
    let onPlay: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DAILY CHALLENGE · \(category.uppercased())")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            Label {
                Text(isDone ? "Done for today — come back tomorrow" : subtitle)
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
            } icon: {
                Image(systemName: isDone ? "checkmark.seal.fill" : "flame")
                    .foregroundStyle(isDone ? Theme.success : Theme.danger)
            }

            Button(isDone ? "Practice more" : "Play now", action: onPlay)
                .buttonStyle(PrimaryButtonStyle())
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : 200)
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pqCard(fill: Theme.highlight)
        .accessibilityElement(children: .contain)
    }
}

/// One square category button (icon + name).
private struct CategoryTile: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: CategoryIcon.name(for: title))
                    .font(.title3)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: 80)
            .pqCard(shadow: false)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens this category in Practice")
    }
}

/// Shown until Jaffar's Tournaments feature (Feature 9) provides live tournaments.
private struct NoTournamentsCard: View {
    let onRooms: () -> Void

    var body: some View {
        AdaptiveStack(spacing: 14) {
            Image(systemName: "trophy")
                .font(.title3)
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .background(Theme.highlight, in: .rect(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.ink, lineWidth: Theme.border))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("No live tournaments right now")
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.ink)
                Text("Join a room to play with others meanwhile.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button("Rooms", action: onRooms)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)                  // HIG: at least 44 pt to tap
                .overlay(Capsule().stroke(Theme.ink, lineWidth: Theme.border))
                .contentShape(.capsule)
                .buttonStyle(.plain)
        }
        .padding(14)
        .pqCard(shadow: false)
    }
}

#if DEBUG
#Preview("Home") {
    HomeView()
        .environment(SessionStore.preview)
}
#endif
