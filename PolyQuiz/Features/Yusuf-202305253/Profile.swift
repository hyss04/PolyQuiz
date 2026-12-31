//
//  Profile.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  Figma screens: Profile (2:285), Profile saved (2:367), Profile empty (27:366),
//  Edit Profile (2:452), Settings (27:463), Delete account (27:540), Change Password (27:628),
//  My Progress (27:232), Game Review (27:322), Notifications (27:166).
//  State and logic live in ViewModels/.
//

import Charts
import PhotosUI
import SwiftUI

/// Screens that can be opened from the Profile tab.
enum ProfileRoute: Hashable {
    case editProfile
    case settings
    case changePassword
    case progress
    case history
    case review(GameResult)
    case notifications
    case publicProfile(String)      // user id
    case mistakes
    case recap
    case badges
    case friends
}

// MARK: - Profile

/// The Profile tab: avatar, stats, badges and quiz history.
struct ProfileView: View {
    /// Opens the Practice tab ("Play your first game", "Practice this category").
    /// Opens Practice, on a category when the button names one.
    var onPlay: (PracticeRequest?) -> Void = { _ in }

    @Environment(SessionStore.self) private var session
    /// Badges, their progress and the pinned ones.
    @Environment(AppSessionStore.self) private var app
    @Environment(FriendsStore.self) private var friends: FriendsStore?
    @State private var profile = ProfileViewModel()
    @State private var settings = SettingsViewModel()
    @State private var path: [ProfileRoute] = []
    /// Preference set in Settings (0 = off); @AppStorage redraws the Profile when it changes.
    @AppStorage(WeeklyGoal.key) private var weeklyGoal = 0
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                header

                ScrollView {
                    if let user = session.user {
                        content(for: user)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 24)
                            .frame(maxWidth: horizontalSizeClass == .regular ? 960 : 600)
                            .frame(maxWidth: .infinity)
                    }
                }
                .refreshable {
                    if let user = session.user { await profile.load(for: user) }
                }
                .bannerOverlay($profile.banner)
            }
            .background(Theme.background)
            .toolbar(.hidden, for: .navigationBar)
            // Live: stays connected to Firestore while the Profile tab exists.
            .task(id: session.user?.id) {
                if let user = session.user { await profile.watch(for: user) }
            }
            .navigationDestination(for: ProfileRoute.self, destination: destination)
        }
    }

    /// Only a gear: Edit Profile and Notifications are inside Settings.
    private var header: some View {
        HeaderBand(title: "Profile") {
            EmptyView()
        } trailing: {
            NavigationLink(value: ProfileRoute.settings) {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Settings")
        }
    }

    /// iPhone: one column. iPad (regular width): details on the left, history on the right.
    @ViewBuilder
    private func content(for user: User) -> some View {
        if horizontalSizeClass == .regular {
            HStack(alignment: .top, spacing: 32) {
                VStack(alignment: .leading, spacing: 24) {
                    identity(for: user)
                    stats
                    badges
                }
                .frame(maxWidth: 380)
                history
            }
        } else {
            VStack(alignment: .leading, spacing: 24) {
                identity(for: user)
                stats
                badges
                history
            }
        }
    }

    /// Photo, name and favourites.
    private func identity(for user: User) -> some View {
        VStack(spacing: 6) {
            ProfileAvatar(initial: user.initial, photoURL: user.PFP, size: 88)
                .padding(.bottom, 4)
            Text(user.name)
                .font(.title2.bold())
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(user.currentFavourites.isEmpty
                 ? "No favourite categories yet"
                 : "Favourites: \(user.currentFavourites.joined(separator: ", "))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            AdaptiveStack(spacing: 20) {
                NavigationLink(value: ProfileRoute.friends) {
                    Label(friendsTitle, systemImage: "person.2")
                        .frame(minHeight: 44)
                }
                NavigationLink(value: ProfileRoute.publicProfile(user.id)) {
                    Label("How others see you", systemImage: "eye")
                        .frame(minHeight: 44)
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.navyLink)
        }
        .frame(maxWidth: .infinity)
    }

    /// "Friends", with how many players added me and wait for me.
    private var friendsTitle: String {
        let new = friends.map { $0.addedMe.subtracting($0.ids).count } ?? 0
        return new == 0 ? "Friends" : "Friends (\(new) new)"
    }

    /// Three tiles in a row; with very large text sizes they wrap onto more rows.
    /// The three Figma stats, then a row of extra ones (streaks, questions, accuracy) and Share.
    private var stats: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 160 : 96),
                                         spacing: 10)],
                      spacing: 10) {
                StatTile(value: "\(profile.gamesPlayed)", label: "Games")
                StatTile(value: profile.winRateText, label: "Win rate")
                StatTile(value: profile.averageScoreText, label: "Avg score")
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 160 : 72),
                                         spacing: 8)],
                      spacing: 8) {
                MiniStat(icon: "flame", value: ProfileViewModel.daysText(profile.currentStreak), label: "Streak")
                MiniStat(icon: "trophy", value: ProfileViewModel.daysText(profile.bestStreak), label: "Best streak")
                MiniStat(icon: "questionmark.circle", value: "\(profile.questionsAnswered)", label: "Questions")
                MiniStat(icon: "target", value: profile.accuracyText, label: "Accuracy")
            }

            if weeklyGoal > 0 {
                WeeklyGoalCard(played: WeeklyGoal.gamesThisWeek(profile.results), goal: weeklyGoal)
            } else {
                NavigationLink(value: ProfileRoute.settings) {
                    Label("Set a weekly goal", systemImage: "scope")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.navyLink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }

            if profile.gamesPlayed > 0 {
                NavigationLink(value: ProfileRoute.recap) {
                    MonthlyRecapCard(recap: MonthlyRecap.make(for: .now, results: profile.results))
                }
                .buttonStyle(.plain)
            }

            if let user = session.user, profile.gamesPlayed > 0 {
                ShareLink(item: ShareableProgress(card: progressCard(for: user)),
                          preview: SharePreview("My PolyQuiz progress", image: Image(.logo))) {
                    Label("Share my progress", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.navyLink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
        }
        .redacted(reason: profile.hasLoaded ? [] : .placeholder)
    }

    private func progressCard(for user: User) -> ProgressCardData {
        ProgressCardData(name: user.name, initial: user.initial,
                         games: "\(profile.gamesPlayed)", winRate: profile.winRateText,
                         average: profile.averageScoreText,
                         streak: ProfileViewModel.daysText(profile.bestStreak),
                         mostPlayed: profile.mostPlayedCategory ?? "–")
    }

    /// Up to five badges; a tap opens all of them.
    private var badges: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Badges") {
                NavigationLink("View all", value: ProfileRoute.badges)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.navyLink)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            NavigationLink(value: ProfileRoute.badges) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        ForEach(app.badges.forProfile(pinned: app.pinnedBadgeIDs)) { badge in
                            BadgeIcon(badge: badge, size: 56)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    Text("\(app.badges.filter(\.isUnlocked).count) of \(app.badges.count) unlocked")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .pqCard(shadow: false)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Opens all badges")
        }
    }

    /// The latest games and the links to all games and mistakes.
    private var history: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Quiz history") {
                NavigationLink("View progress", value: ProfileRoute.progress)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.navyLink)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }

            if !profile.hasLoaded {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else if profile.results.isEmpty {
                EmptyHistoryCard(onPlay: { onPlay(nil) })
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(profile.recentResults) { result in
                        NavigationLink(value: ProfileRoute.review(result)) {
                            HistoryRow(result: result)
                        }
                        .buttonStyle(.plain)
                    }
                }

                AdaptiveStack(spacing: 8) {
                    NavigationLink(value: ProfileRoute.history) {
                        Label("All \(profile.gamesPlayed) games", systemImage: "list.bullet")
                            .frame(minHeight: 44)
                    }
                    Spacer(minLength: 0)
                    NavigationLink(value: ProfileRoute.mistakes) {
                        Label(mistakesTitle, systemImage: "xmark.circle")
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.navyLink)
                .frame(minHeight: 44)
            }
        }
    }

    private var mistakesTitle: String {
        let count = MistakesViewModel.toFixCount(profile.results)
        return count == 0 ? "My mistakes" : "My mistakes (\(count))"
    }

    /// The screen for each route.
    @ViewBuilder
    private func destination(for route: ProfileRoute) -> some View {
        switch route {
        case .editProfile:
            if let user = session.user {
                EditProfileView(user: user) {
                    // Opened from Settings: go back to the Profile so the "saved" banner shows.
                    path.removeAll()
                    profile.banner = .profileSaved
                }
            }
        case .settings:
            SettingsView(viewModel: settings)
        case .changePassword:
            ChangePasswordView { settings.banner = .passwordChanged }
        case .progress:
            MyProgressView(results: profile.results, onPractice: { onPlay(nil) })
        case .history:
            HistoryView(profile: profile, onPractice: { onPlay(nil) })
        case .review(let result):
            GameReviewView(result: result, onPractice: { onPlay(.category(result.category)) })
        case .notifications:
            NotificationsView()
        case .publicProfile(let userID):
            PublicProfileView(userID: userID)
        case .mistakes:
            MistakesView(profile: profile, onPractice: { onPlay(.category($0)) })
        case .recap:
            MonthlyRecapView(profile: profile, onPractice: { onPlay(nil) })
        case .badges:
            BadgesScreen()
        case .friends:
            FriendsView()
        }
    }
}

/// Figma 27:366 — shown in Quiz history before the first game.
private struct EmptyHistoryCard: View {
    let onPlay: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "list.bullet.rectangle")
                .font(.title3)
                .foregroundStyle(Theme.ink)
                .frame(width: 56, height: 56)
                .background(Theme.surface, in: .circle)
                .overlay(Circle().stroke(Theme.outline, lineWidth: Theme.border))
                .accessibilityHidden(true)
            Text("No games yet")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Play your first game to see your history here.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Play your first game", action: onPlay)
                .buttonStyle(PrimaryButtonStyle())
                .frame(maxWidth: 240)
                .padding(.top, 6)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .pqCard(fill: Theme.highlight, shadow: false)
    }
}

// MARK: - Edit Profile

/// Figma 2:452 — change profile picture, username and favourite categories (no language option: the app is English only).
/// Built as a `Form` (the brief asks for Form/List for forms), styled with the PolyQuiz colours.
struct EditProfileView: View {
    let onSaved: () -> Void
    @State private var viewModel: EditProfileViewModel
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isUsernameFocused: Bool

    init(user: User, onSaved: @escaping () -> Void) {
        _viewModel = State(initialValue: EditProfileViewModel(user: user))
        self.onSaved = onSaved
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Edit Profile", onBack: leave)

            Form {
                photoSection

                Section {
                    TextField("Username", text: $viewModel.username)
                        .textContentType(.nickname)
                        .submitLabel(.done)
                        .focused($isUsernameFocused)
                } header: {
                    Text("Username")
                } footer: {
                    if let error = viewModel.usernameError {
                        Label(error, systemImage: "exclamationmark.circle")
                            .foregroundStyle(Theme.danger)
                    } else {
                        Text("Shown on your profile, leaderboards and in rooms.")
                    }
                }
                .listRowBackground(Theme.surface)

                Section("Favourite categories") {
                    FlowLayout(spacing: 8) {
                        ForEach(QuizCategory.all, id: \.self) { category in
                            ChipButton(title: category,
                                       isSelected: viewModel.favourites.contains(category)) {
                                viewModel.toggle(category)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(Theme.surface)

                Section {
                    VStack(spacing: 16) {
                        Button {
                            isUsernameFocused = false
                            Task {
                                if await viewModel.save(using: session) {
                                    onSaved()
                                }
                            }
                        } label: {
                            LoadingLabel(title: "Save Changes", isLoading: viewModel.isSaving)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(viewModel.isSaving || viewModel.isLoadingPhoto)

                        Button("Cancel", action: leave)
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    .listRowBackground(Color.clear)
                    // Room on both sides, so the row doesn't cut the outline or the shadow.
                    .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 8, trailing: 4))
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .bannerOverlay($viewModel.banner)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: $viewModel.cropping) { crop in
            PhotoCropView(viewModel: crop,
                          onUse: viewModel.useCroppedPhoto,
                          onCancel: { viewModel.cropping = nil })
        }
        .confirmationDialog("Discard your changes?", isPresented: $viewModel.isDiscardDialogShown,
                            titleVisibility: .visible) {
            Button("Discard changes", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) {}
        } message: {
            Text("Your new name, categories or photo haven't been saved.")
        }
    }

    private func leave() {
        isUsernameFocused = false
        if viewModel.requestLeave() { dismiss() }
    }

    /// Avatar with "Choose photo" (opens the photo library) and "Remove photo".
    private var photoSection: some View {
        Section {
            VStack(spacing: 12) {
                ZStack {
                    switch viewModel.photoPreview {
                    case .new(let image):
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 104, height: 104)
                            .clipShape(.circle)
                            .overlay(Circle().stroke(Theme.outline, lineWidth: Theme.border))
                    case .saved(let address):
                        ProfileAvatar(initial: initial, photoURL: address, size: 104)
                    case .none:
                        ProfileAvatar(initial: initial, photoURL: nil, size: 104)
                    }
                    if viewModel.isLoadingPhoto {
                        ProgressView()
                            .frame(width: 104, height: 104)
                            .background(.ultraThinMaterial, in: .circle)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel(viewModel.hasPhoto ? "Profile picture" : "No profile picture")

                HStack(spacing: 20) {
                    PhotosPicker(selection: $viewModel.pickerItem, matching: .images) {
                        Label(viewModel.hasPhoto ? "Change photo" : "Choose photo",
                              systemImage: "photo.on.rectangle")
                    }
                    .foregroundStyle(Color.navyLink)
                    if viewModel.hasPhoto {
                        Button("Remove", role: .destructive) { viewModel.removePhoto() }
                            .foregroundStyle(Theme.danger)
                    }
                }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.borderless)            // two separate buttons in one Form row
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .listRowBackground(Color.clear)
        } footer: {
            if !CloudinaryConfig.isSetUp {
                Text("Photo uploads aren't set up yet.")
            }
        }
    }

    private var initial: String {
        viewModel.username.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "?"
    }
}

/// Shown after picking a photo: drag to move, pinch to zoom, inside a round mask.
struct PhotoCropView: View {
    let viewModel: PhotoCropViewModel
    let onUse: (Data) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let side = min(proxy.size.width - 48, proxy.size.height - 120, 380)
                VStack(spacing: 24) {
                    Spacer(minLength: 0)
                    cropArea(side: side)
                    Text("Drag to move · Pinch to zoom")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", action: onCancel)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Use photo") {
                            if let jpeg = viewModel.crop(side: side) { onUse(jpeg) }
                        }
                        .fontWeight(.semibold)
                    }
                    ToolbarItem(placement: .bottomBar) {
                        Button("Reset") { withAnimation(.snappy) { viewModel.reset() } }
                    }
                }
            }
            .navigationTitle("Move and Scale")
            .navigationBarTitleDisplayMode(.inline)
            .background(Color.black)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled()
    }

    /// The photo that is moved and zoomed, with the round frame.
    private func cropArea(side: CGFloat) -> some View {
        let shown = viewModel.displayedSize(side: side)
        return Image(uiImage: viewModel.image)
            .resizable()
            .frame(width: shown.width, height: shown.height)
            .offset(viewModel.offset)
            .frame(width: side, height: side)
            .clipped()
            .overlay {
                // Darken everything outside the circle (even-odd fill makes a hole).
                Rectangle()
                    .path(in: CGRect(x: 0, y: 0, width: side, height: side))
                    .addingCircleHole(diameter: side)
                    .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
                    .allowsHitTesting(false)
                Circle().stroke(.white.opacity(0.9), lineWidth: 2)
                    .allowsHitTesting(false)
            }
            .contentShape(.rect)
            .gesture(
                DragGesture()
                    .onChanged { viewModel.dragChanged(by: $0.translation, side: side) }
                    .onEnded { _ in viewModel.gestureEnded() }
                    .simultaneously(with:
                        MagnifyGesture()
                            .onChanged { viewModel.pinchChanged(by: $0.magnification, side: side) }
                            .onEnded { _ in viewModel.gestureEnded() })
            )
            .accessibilityLabel("Photo preview")
            .accessibilityHint("Drag to move the photo and pinch to zoom")
    }
}

private extension Path {
    /// The same square with a round hole in the middle (used with an even-odd fill).
    func addingCircleHole(diameter: CGFloat) -> Path {
        var path = self
        path.addEllipse(in: CGRect(x: 0, y: 0, width: diameter, height: diameter))
        return path
    }
}

// MARK: - Settings

/// Figma 27:463 — account details, preferences, log out and delete account.
/// A standard iOS `Form` (the brief asks for Form/List for forms), on the PolyQuiz background.
struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var isTermsShown = false

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Settings", onBack: { dismiss() })

            Form {
                Group {
                    Section("Account") {
                        HStack(spacing: 14) {
                            ProfileAvatar(initial: session.user?.initial ?? "?",
                                          photoURL: session.user?.PFP, size: 48)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(session.user?.name ?? "")
                                    .font(.headline)
                                Text(session.user?.userRole.title ?? "")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)

                        NavigationLink(value: ProfileRoute.editProfile) {
                            Label("Edit profile", systemImage: "pencil")
                        }
                        NavigationLink(value: ProfileRoute.notifications) {
                            Label("Notifications", systemImage: "bell")
                        }

                        LabeledContent("Email") {
                            Text(session.user?.email ?? "")
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        if let email = session.user?.email, !SessionStore.isDemoEmail(email) {
                            emailStatusRow
                        }
                        Button("Change email") { viewModel.askToChangeEmail() }
                            .foregroundStyle(Theme.ink)
                        NavigationLink("Change password", value: ProfileRoute.changePassword)
                    }

                    if let user = session.user, user.userRole != .Admin {
                        RoleSection(user: user, viewModel: viewModel)
                    }

                    Section {
                        Toggle(isOn: $viewModel.notificationsOn) {
                            Label("Daily reminder", systemImage: "bell")
                        }
                        .tint(Color.navyLink)

                        if viewModel.notificationsOn {
                            DatePicker(selection: $viewModel.reminderTime, displayedComponents: .hourAndMinute) {
                                Label("Reminder time", systemImage: "clock")
                            }
                            #if DEBUG
                            Button {
                                Task {
                                    await ReminderService.shared.sendTest(
                                        streak: 0, favourites: session.user?.favouriteCategories ?? [])
                                }
                            } label: {
                                Label("Send a test reminder (5 s)", systemImage: "paperplane")
                            }
                            .foregroundStyle(Color.navyLink)
                            #endif
                        }

                        Picker(selection: $viewModel.weeklyGoal) {
                            ForEach(WeeklyGoal.options, id: \.self) { Text(WeeklyGoal.title(for: $0)).tag($0) }
                        } label: {
                            Label("Weekly goal", systemImage: "scope")
                        }
                        .pickerStyle(.menu)

                        Picker(selection: $viewModel.appearance) {
                            ForEach(AppAppearance.allCases) { Label($0.rawValue, systemImage: $0.icon).tag($0) }
                        } label: {
                            Label("Dark mode", systemImage: "circle.lefthalf.filled")
                        }
                        .pickerStyle(.menu)
                        .accessibilityHint("Light, Dark, or Automatic to match your iPhone")
                    } header: {
                        Text("Preferences")
                    } footer: {
                        if viewModel.notificationsDenied {
                            Text("Notifications are turned off for PolyQuiz in the iOS Settings app.")
                                .foregroundStyle(Theme.danger)
                        } else {
                            Text("A reminder to keep your streak, only on days you haven't played yet. Dark mode: Automatic follows your iPhone. Saved on this device.")
                        }
                    }

                    Section {
                        Toggle(isOn: Binding(
                            get: { viewModel.statsPublic },
                            set: { isPublic in
                                guard let uid = session.user?.id else { return }
                                Task { await viewModel.setStatsPublic(isPublic, for: uid) }
                            })) {
                            Label("Show my stats to other players", systemImage: "eye")
                        }
                        .tint(Color.navyLink)
                        .disabled(viewModel.isSavingPrivacy)
                    } header: {
                        Text("Privacy")
                    } footer: {
                        Text(viewModel.statsPublic
                             ? "Other players can see your games, win rate, scores and streak on your public profile. Your email is never shown."
                             : "Other players only see your name, photo, favourites and badges.")
                    }

                    Section("About") {
                        Button {
                            isTermsShown = true
                        } label: {
                            Label("Terms of Service", systemImage: "doc.text")
                        }
                        .foregroundStyle(Theme.ink)
                    }

                    Section {
                        Group {
                            Button(role: .destructive) {
                                session.logOut()
                            } label: {
                                Label("Log out", systemImage: "rectangle.portrait.and.arrow.right")
                            }
                            Button(role: .destructive) {
                                viewModel.askToDelete()
                            } label: {
                                Label("Delete account", systemImage: "trash")
                            }
                        }
                        .foregroundStyle(Theme.danger)
                    } footer: {
                        Text("PolyQuiz v\(appVersion) · Bahrain Polytechnic")
                            .frame(maxWidth: .infinity)
                            .padding(.top, 12)
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .tint(Color.navyLink)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .bannerOverlay($viewModel.banner)
            .sheet(isPresented: $isTermsShown) { TermsView() }
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await session.refreshEmailStatus()
            await viewModel.checkPermission()
            if let uid = session.user?.id { await viewModel.loadPrivacy(for: uid) }
        }
        .sheet(isPresented: $viewModel.isDeleteSheetShown) {
            DeleteAccountSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.isChangeEmailShown) {
            ChangeEmailSheet(viewModel: viewModel)
        }
    }

    /// "Verified", or "Not verified" with a button that sends the link again.
    @ViewBuilder
    private var emailStatusRow: some View {
        if session.isEmailVerified {
            Label("Email verified", systemImage: "checkmark.seal.fill")
                .foregroundStyle(Theme.success)
        } else {
            HStack {
                Label("Not verified yet", systemImage: "exclamationmark.circle")
                    .foregroundStyle(Theme.warning)
                Spacer()
                Button {
                    Task { await viewModel.sendVerification(using: session) }
                } label: {
                    if viewModel.isSendingVerification { ProgressView() } else { Text("Send link") }
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Color.navyLink)
                .disabled(viewModel.isSendingVerification)
            }
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
}

/// The ladder Player → Quiz Creator → Challenge Host. Players keep playing while an admin decides.
private struct RoleSection: View {
    let user: User
    let viewModel: SettingsViewModel
    @Environment(SessionStore.self) private var session

    var body: some View {
        Section {
            if let requested = user.requestedRole, requested > user.userRole {
                Label("Waiting for an admin: \(requested.title)", systemImage: "hourglass")
                Button("Cancel request", role: .destructive) {
                    Task { await viewModel.requestRole(nil, using: session) }
                }
                .foregroundStyle(Theme.danger)
            } else {
                ForEach(user.userRole.requestable, id: \.self) { role in
                    Button {
                        Task { await viewModel.requestRole(role, using: session) }
                    } label: {
                        Label("Ask to be a \(role.title)", systemImage: role.icon)
                    }
                    .foregroundStyle(Color.navyLink)
                }
            }
        } header: {
            Text("Role: \(user.userRole.title)")
        } footer: {
            Text(UserRole.ladderText)
        }
        .disabled(viewModel.isSavingRole)
    }
}

/// New email + password; Firebase emails a link to the new address, and the email only
/// changes after the user taps it (so a typo can't lock them out).
private struct ChangeEmailSheet: View {
    @Bindable var viewModel: SettingsViewModel
    @Environment(SessionStore.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let sentTo = viewModel.emailLinkSentTo {
                StatusMessage(icon: "envelope.badge", iconColor: Theme.ink, fill: Theme.highlight,
                              title: "Check your new inbox",
                              message: "We sent a link to \(sentTo). Your email changes after you tap it, then log in again with the new address.")
                Button("Done") { viewModel.isChangeEmailShown = false }
                    .buttonStyle(PrimaryButtonStyle())
            } else {
                Text("Change email")
                    .font(.title3.bold())
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("We'll send a link to the new address to confirm it's yours.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                LabeledField("New email", error: viewModel.newEmailError) {
                    EmailField(text: $viewModel.newEmail)
                }
                LabeledField("Your password", error: viewModel.emailPasswordError) {
                    PasswordField(placeholder: "Password",
                                  text: $viewModel.emailPassword,
                                  isVisible: $viewModel.isEmailPasswordVisible)
                }

                VStack(spacing: 14) {
                    Button {
                        Task { await viewModel.changeEmail(using: session) }
                    } label: {
                        LoadingLabel(title: "Send confirmation link", isLoading: viewModel.isChangingEmail)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(viewModel.isChangingEmail)

                    Button("Cancel") { viewModel.isChangeEmailShown = false }
                        .buttonStyle(SecondaryButtonStyle())
                }
                .padding(.top, 4)
            }
        }
        .padding(24)
        .padding(.top, 12)
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.large])
        .presentationBackground(Theme.sheet)
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(viewModel.isChangingEmail)
    }
}

/// Figma 27:540 — confirm before deleting the account.
private struct DeleteAccountSheet: View {
    @Bindable var viewModel: SettingsViewModel
    @Environment(SessionStore.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "trash")
                    .font(.title2)
                    .foregroundStyle(Theme.danger)
                    .accessibilityHidden(true)
                Text("Delete account?")
                    .font(.title3.bold())
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
            }

            Text("This permanently deletes your profile, history and badges. This cannot be undone.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            // Firebase asks for the password again before an account can be deleted.
            LabeledField("Enter your password to confirm", error: viewModel.deleteError) {
                PasswordField(placeholder: "Password",
                              text: $viewModel.deletePassword,
                              isVisible: $viewModel.isDeletePasswordVisible)
            }

            VStack(spacing: 14) {
                Button {
                    Task { await viewModel.deleteAccount(using: session) }
                } label: {
                    LoadingLabel(title: "Delete", isLoading: viewModel.isDeleting)
                }
                .buttonStyle(DangerButtonStyle())
                .disabled(viewModel.isDeleting)

                Button("Cancel") { viewModel.isDeleteSheetShown = false }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, 4)
        }
        .padding(24)
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.sheet)
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(viewModel.isDeleting)
    }
}

// MARK: - Change Password

/// Figma 27:628 — current password, then the new one twice.
struct ChangePasswordView: View {
    let onChanged: () -> Void
    @State private var viewModel = ChangePasswordViewModel()
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Change Password", onBack: { dismiss() })

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    LabeledField("Current password", error: viewModel.currentError) {
                        PasswordField(placeholder: "Current password",
                                      text: $viewModel.currentPassword,
                                      isVisible: $viewModel.isCurrentVisible)
                    }
                    // .oneTimeCode on the new-password fields stops iOS's "Use Strong Password"
                    // sheet from taking over the keyboard (same fix as Sign Up).
                    LabeledField("New password", error: viewModel.newError) {
                        PasswordField(placeholder: "New password",
                                      text: $viewModel.newPassword,
                                      isVisible: $viewModel.isNewVisible,
                                      contentType: .oneTimeCode)
                    }
                    LabeledField("Confirm new password", error: viewModel.confirmError) {
                        PasswordField(placeholder: "Repeat new password",
                                      text: $viewModel.confirmPassword,
                                      isVisible: $viewModel.isConfirmVisible,
                                      contentType: .oneTimeCode)
                    }

                    Text(ChangePasswordViewModel.rule)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        Task {
                            if await viewModel.update(using: session) {
                                onChanged()
                                dismiss()
                            }
                        }
                    } label: {
                        LoadingLabel(title: "Update password", isLoading: viewModel.isSaving)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(viewModel.isSaving)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .bannerOverlay($viewModel.banner)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }
}

// MARK: - All games

/// Every past game (design document Feature 2, step 4): a `List` grouped by month, with
/// filters (outcome, category) and a search box. Tapping a game opens Game Review.
struct HistoryView: View {
    let profile: ProfileViewModel
    var onPractice: () -> Void = {}
    @State private var viewModel = HistoryViewModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let sections = viewModel.sections(profile.results)
        let shown = sections.reduce(0) { $0 + $1.results.count }

        VStack(spacing: 0) {
            HeaderBand(title: "All Games", onBack: { dismiss() })

            List {
                VStack(alignment: .leading, spacing: 10) {
                    filters
                    Text(viewModel.isFiltering
                         ? "\(shown) of \(profile.results.count) games"
                         : "\(profile.results.count) games")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 4, trailing: 20))

                if profile.results.isEmpty {
                    EmptyHistoryCard(onPlay: onPractice)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } else if sections.isEmpty {
                    noMatches
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }

                ForEach(sections) { section in
                    Section {
                        ForEach(section.results) { result in
                            HistoryRow(result: result)
                                .overlay {
                                    // A hidden link, so the row keeps its card look (no List chevron).
                                    NavigationLink(value: ProfileRoute.review(result)) { EmptyView() }
                                        .opacity(0)
                                }
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                        }
                    } header: {
                        Text(section.title)
                            .font(.headline)
                            .foregroundStyle(Theme.ink)
                            .textCase(nil)
                            .padding(.horizontal, 4)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
            .animation(.snappy, value: shown)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
    }

    /// Search, outcome chips and category menu.
    private var filters: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Search category or question", text: $viewModel.searchText)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                if !viewModel.searchText.isEmpty {
                    Button { viewModel.searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 46)
            .background(Theme.surface, in: .rect(cornerRadius: Theme.radius))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.outline, lineWidth: Theme.border))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(HistoryViewModel.Outcome.allCases) { outcome in
                        ChipButton(title: outcome.rawValue, isSelected: viewModel.outcome == outcome) {
                            viewModel.outcome = outcome
                        }
                    }
                    Menu {
                        Picker("Category", selection: $viewModel.category) {
                            Text("All categories").tag(String?.none)
                            ForEach(QuizCategory.all, id: \.self) { Text($0).tag(String?.some($0)) }
                        }
                    } label: {
                        Label(viewModel.category ?? "Category", systemImage: "line.3.horizontal.decrease")
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 34)
                            .foregroundStyle(viewModel.category == nil ? Theme.ink : Theme.onSelected)
                            .background(viewModel.category == nil ? Theme.surface : Theme.selected, in: .capsule)
                            .overlay(Capsule().stroke(Theme.outline, lineWidth: Theme.border))
                            .padding(.vertical, 5)         // 44 pt to tap (HIG)
                            .contentShape(.rect)
                    }
                    .accessibilityLabel("Category filter")
                    .accessibilityValue(viewModel.category ?? "All categories")
                }
                .padding(2)
            }
        }
    }

    /// Shown when no game fits the filters.
    private var noMatches: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("No games match")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Button("Clear filters") { viewModel.clearFilters() }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.navyLink)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}

// MARK: - My Progress

/// Figma 27:232 — accuracy chart for a week, month or all time, and scores by category.
struct MyProgressView: View {
    /// The Profile's live games; the chart follows them when they change.
    let results: [GameResult]
    var onPractice: () -> Void = {}
    @State private var viewModel: ProgressViewModel
    @Environment(\.dismiss) private var dismiss

    init(results: [GameResult], onPractice: @escaping () -> Void = {}) {
        self.results = results
        _viewModel = State(initialValue: ProgressViewModel(results: results))
        self.onPractice = onPractice
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "My Progress", onBack: { dismiss() })

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    PillPicker(options: ProgressViewModel.Period.allCases, title: \.rawValue,
                               selection: $viewModel.period.animation(.snappy))

                    accuracyCard

                    SectionTitle("Activity")
                    ActivityCalendarCard(results: results)

                    SectionTitle("By category")
                    if viewModel.categoryScores.isEmpty {
                        Text("Play a game to see how you do in each category.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        CategoryChart(scores: viewModel.categoryScores)
                            .padding(16)
                            .pqCard(shadow: false)
                    }

                    if let strongest = viewModel.strongest {
                        FlowLayout(spacing: 10) {
                            TagLabel(text: "Strongest: \(strongest.name)", fill: Theme.success)
                            if let weakest = viewModel.needsWork {
                                TagLabel(text: "Needs work: \(weakest.name)", fill: Theme.warning)
                            }
                        }
                    }

                    if let last = viewModel.lastGame {
                        NavigationLink(value: ProfileRoute.review(last)) {
                            Text("Review last game")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: results) { _, newResults in viewModel.results = newResults }
    }

    /// Average accuracy and the bar chart.
    private var accuracyCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(selectedBar.map { "\($0.label) accuracy" } ?? "Accuracy")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(selectedBar.map(Self.valueText) ?? viewModel.averageText)
                    .font(.title3.bold())
                    .contentTransition(.numericText())
            }
            .foregroundStyle(Theme.ink)

            AccuracyChart(bars: viewModel.bars, average: viewModel.averageAccuracy, selectedID: $selectedID)
                .frame(height: 160)

            Text("Touch and hold a bar to see its value. Dashed line = average.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .pqCard(shadow: false)
        .onChange(of: viewModel.period) { selectedID = nil }
    }

    @State private var selectedID: String?

    private var selectedBar: ProgressViewModel.Bar? {
        selectedID.flatMap { id in viewModel.bars.first { "\($0.id)" == id } }
    }

    private nonisolated static func valueText(_ bar: ProgressViewModel.Bar) -> String {
        bar.accuracy.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "No games"
    }
}

/// Accuracy for each day / week / month, drawn with Swift Charts.
/// Bars are keyed by their position (labels like "T" or "S" repeat in a week).
private struct AccuracyChart: View {
    let bars: [ProgressViewModel.Bar]
    let average: Double?
    @Binding var selectedID: String?

    var body: some View {
        Chart {
            ForEach(bars) { bar in
                BarMark(x: .value("Period", "\(bar.id)"),
                        y: .value("Accuracy", bar.accuracy ?? 0.03),
                        width: .ratio(0.6))
                    .foregroundStyle(bar.isCurrent ? Theme.cyan : Color.navyLink)
                    .cornerRadius(4)
                    .opacity(bar.accuracy == nil ? 0.25
                             : (selectedID == nil || selectedID == "\(bar.id)") ? 1 : 0.4)
                    .accessibilityLabel(bar.label)
                    .accessibilityValue(bar.accuracy.map { $0.formatted(.percent.precision(.fractionLength(0))) }
                                        ?? "No games")
            }
            if let average {
                RuleMark(y: .value("Average", average))
                    .foregroundStyle(Theme.warning)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    .accessibilityLabel("Average")
                    .accessibilityValue(average.formatted(.percent.precision(.fractionLength(0))))
            }
        }
        .chartYScale(domain: 0...1)
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 0.5, 1]) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let number = value.as(Double.self) {
                        Text(number.formatted(.percent.precision(.fractionLength(0))))
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let id = value.as(String.self), let bar = bars.first(where: { "\($0.id)" == id }) {
                        Text(bar.label)
                    }
                }
            }
        }
        .chartXSelection(value: $selectedID)
        .animation(.snappy, value: bars.map(\.accuracy))
    }
}

/// Accuracy per category (best first) as horizontal bars, coloured green / amber / red.
private struct CategoryChart: View {
    let scores: [ProgressViewModel.CategoryScore]

    private func color(_ accuracy: Double) -> Color {
        accuracy >= 0.7 ? Theme.success : accuracy >= 0.5 ? Theme.warning : Theme.danger
    }

    var body: some View {
        Chart(scores) { score in
            BarMark(x: .value("Accuracy", score.accuracy),
                    y: .value("Category", score.name),
                    height: .fixed(16))
                .foregroundStyle(color(score.accuracy))
                .cornerRadius(8)
                .annotation(position: .top, alignment: .leading, spacing: 4) {
                    Text(score.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                }
                .annotation(position: .trailing, spacing: 6) {
                    Text(score.accuracy.formatted(.percent.precision(.fractionLength(0))))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                }
        }
        .chartXScale(domain: 0...1.15)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: CGFloat(scores.count) * 54)
    }
}

/// Small label, for example the difficulty.
private struct TagLabel: View {
    let text: String
    let fill: Color

    var body: some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(fill == Theme.warning ? .black : .white)
            .padding(.horizontal, 16)
            .frame(minHeight: 34)
            .background(fill, in: .capsule)
            .overlay(Capsule().stroke(Theme.outline, lineWidth: Theme.border))
    }
}

// MARK: - Game Review

/// Figma 27:322 — every question of a finished game with the player's answer.
struct GameReviewView: View {
    let result: GameResult
    var onPractice: () -> Void = {}
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Game Review", onBack: { dismiss() })

            ScrollView {
                VStack(spacing: 12) {
                    summary
                        .padding(.bottom, 8)

                    if result.answers.isEmpty {
                        Text("The questions of this game weren't saved.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 24)
                    }
                    ForEach(Array(result.answers.enumerated()), id: \.element.id) { index, answer in
                        QuestionReviewCard(number: index + 1, answer: answer)
                    }

                    Button("Practice this category", action: onPractice)
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 28)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }

    /// Score, category and date of the game.
    private var summary: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(result.title)
                    .font(.title3.bold())
                    .foregroundStyle(Theme.ink)
                Text(summaryLine)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(result.score) / \(result.total)")
                .font(.subheadline.bold())
                .foregroundStyle(Theme.onSelected)
                .padding(.horizontal, 22)
                .frame(minHeight: 34)
                .background(Theme.selected, in: .capsule)
        }
        .padding(16)
        .pqCard(fill: Theme.highlight)
        .accessibilityElement(children: .combine)
    }

    private var summaryLine: String {
        var parts = ["\(result.score) / \(result.total)"]
        if let place = result.placeText { parts.append("\(place) place") }
        parts.append(result.playedAt.formatted(.dateTime.day().month(.abbreviated)))
        return parts.joined(separator: " · ")
    }
}

/// One question with the player's answer and the right one.
private struct QuestionReviewCard: View {
    let number: Int
    let answer: AnsweredQuestion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Q\(number)")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Text(answer.question)
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if answer.isCorrect {
                answerLine("Your answer: \(answer.yourAnswer)", icon: "checkmark", color: Theme.success)
            } else {
                answerLine("Your answer: \(answer.yourAnswer)", icon: "xmark", color: Theme.danger)
                answerLine("Correct: \(answer.correctAnswer)", icon: "checkmark", color: Theme.success)
            }
        }
        .padding(14)
        .background(Theme.surface, in: .rect(cornerRadius: Theme.radius))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius)
                .stroke(answer.isCorrect ? Theme.outline : Theme.danger, lineWidth: Theme.border)
        )
        .accessibilityElement(children: .combine)
    }

    private func answerLine(_ text: String, icon: String, color: Color) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: icon).fontWeight(.bold)
        }
        .font(.subheadline)
        .foregroundStyle(color)
    }
}

// MARK: - Notifications

/// Figma 27:166 — messages from the rest of the app (quiz reviews, badges, tournaments…).
struct NotificationsView: View {
    @State private var viewModel = NotificationsViewModel()
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Notifications") {
                HeaderBackButton { dismiss() }
            } trailing: {
                if viewModel.unreadCount > 0 {
                    Button("Read all") {
                        guard let uid = session.user?.id else { return }
                        Task { await viewModel.markAllRead(for: uid) }
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                    .padding(.horizontal, 6)
                    .accessibilityLabel("Mark all as read")
                }
            }

            // A List (the brief asks for List/Form) so each card can be swiped to delete.
            List {
                HStack(spacing: 10) {
                    ChipButton(title: "All", isSelected: viewModel.filter == .all) {
                        viewModel.filter = .all
                    }
                    ChipButton(title: "Unread (\(viewModel.unreadCount))",
                               isSelected: viewModel.filter == .unread) {
                        viewModel.filter = .unread
                    }
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 20, leading: 20, bottom: 8, trailing: 20))

                if !viewModel.hasLoaded {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 200)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } else if viewModel.shown.isEmpty {
                    StatusMessage(icon: "bell.slash", iconColor: Theme.ink, fill: Theme.highlight,
                                  title: viewModel.filter == .all ? "No notifications" : "All caught up",
                                  message: "We'll let you know when something happens.")
                        .padding(.top, 40)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } else {
                    ForEach(viewModel.shown) { notification in
                        Button {
                            guard let uid = session.user?.id else { return }
                            Task { await viewModel.open(notification, for: uid) }
                        } label: {
                            NotificationCard(notification: notification)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                guard let uid = session.user?.id else { return }
                                Task { await viewModel.delete(notification, for: uid) }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(Theme.danger)
                        }
                        .swipeActions(edge: .leading) {
                            if !notification.isRead {
                                Button {
                                    guard let uid = session.user?.id else { return }
                                    Task { await viewModel.open(notification, for: uid) }
                                } label: {
                                    Label("Read", systemImage: "envelope.open")
                                }
                                .tint(Theme.action)
                            }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .animation(.snappy, value: viewModel.shown)
            .refreshable {
                if let uid = session.user?.id { await viewModel.load(for: uid) }
            }
            .bannerOverlay($viewModel.banner)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            if let uid = session.user?.id { await viewModel.watch(for: uid) }
        }
    }
}

/// One notification in the list.
private struct NotificationCard: View {
    let notification: AppNotification

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: style.icon)
                .font(.headline)
                .foregroundStyle(style.iconColor)
                .frame(width: 44, height: 44)
                .background(style.fill, in: .circle)
                .overlay(Circle().stroke(Theme.outline, lineWidth: Theme.border))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(notification.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.ink)
                Text(notification.message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing) {
                Text(shortAge(notification.createdAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                if !notification.isRead {
                    Circle()
                        .fill(Theme.danger)
                        .overlay(Circle().stroke(Theme.outline, lineWidth: 1))
                        .frame(width: 9, height: 9)
                }
            }
        }
        .padding(14)
        .pqCard(fill: notification.isRead ? Theme.surface : Theme.highlight, shadow: false)
        .accessibilityElement(children: .combine)
        .accessibilityValue(notification.isRead ? "" : "Unread")
    }

    /// Icon and colours for each kind of notification.
    private var style: (icon: String, fill: Color, iconColor: Color) {
        switch notification.kind {
        case .quizRejected:  ("xmark", Theme.danger, .white)
        case .quizApproved:  ("checkmark", Theme.success, .white)
        case .badge:         ("star", Theme.cyan, .black)
        case .friendRequest: ("person.2", Theme.surface, Theme.ink)
        case .tournament:    ("trophy", Theme.surface, Theme.ink)
        case .weekly:        ("chart.bar", Theme.surface, Theme.ink)
        case .general:       ("bell", Theme.surface, Theme.ink)
        }
    }

    /// "5m", "2h", "3d", "2w"
    private func shortAge(_ date: Date) -> String {
        let minutes = max(Int(Date.now.timeIntervalSince(date) / 60), 0)
        switch minutes {
        case ..<60:        return "\(max(minutes, 1))m"
        case ..<(60 * 24): return "\(minutes / 60)h"
        case ..<(60 * 24 * 7): return "\(minutes / (60 * 24))d"
        default:           return "\(minutes / (60 * 24 * 7))w"
        }
    }
}

// MARK: - Building blocks

/// Round avatar: the profile picture from Cloudinary, or the first letter of the name
/// while it loads, if it fails, or when there is no picture.
struct ProfileAvatar: View {
    let initial: String
    var photoURL: String?
    var size: CGFloat = 72

    var body: some View {
        AsyncImage(url: avatarURL(photoURL, size: Int(size * 3))) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                Text(initial)
                    .font(.system(size: size * 0.45, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.highlight)
                    .background(Theme.surface)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .overlay(Circle().stroke(Theme.outline, lineWidth: Theme.border))
        .accessibilityHidden(true)
    }
}

/// One number with its label.
private struct StatTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 64)
        .pqCard(shadow: false)
        .accessibilityElement(children: .combine)
    }
}

/// Small stat with an icon (second row on the Profile).
private struct MiniStat: View {
    let icon: String
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.navyLink)
                .accessibilityHidden(true)
            Text(value)
                .font(.subheadline.bold())
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: .rect(cornerRadius: Theme.radius))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.outline.opacity(0.25), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Weekly goal

/// "This week: 4 of 10 games" with a progress ring (Profile).
private struct WeeklyGoalCard: View {
    let played: Int
    let goal: Int

    var body: some View {
        let fraction = WeeklyGoal.fraction(played: played, goal: goal)
        AdaptiveStack(spacing: 14) {
            ZStack {
                Circle().stroke(Theme.muted, lineWidth: 7)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(played >= goal ? Theme.success : Theme.cyan,
                            style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(min(played, 99))")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
            }
            .frame(width: 52, height: 52)
            .animation(.snappy, value: fraction)

            VStack(alignment: .leading, spacing: 2) {
                Text("This week: \(played) of \(goal) games")
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.ink)
                Text(WeeklyGoal.message(played: played, goal: goal))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .pqCard(shadow: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Weekly goal")
        .accessibilityValue("\(played) of \(goal) games. \(WeeklyGoal.message(played: played, goal: goal))")
    }
}

// MARK: - Monthly recap

/// "Your December" on the Profile: this month's games and accuracy, compared with last month.
private struct MonthlyRecapCard: View {
    let recap: MonthlyRecap

    var body: some View {
        AdaptiveStack(spacing: 14) {
            Image(systemName: "calendar.badge.checkmark")
                .font(.title2)
                .foregroundStyle(.black)
                .frame(width: 52, height: 52)
                .background(Theme.cyan, in: .circle)
                .overlay(Circle().stroke(Theme.outline, lineWidth: Theme.border))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Your \(recap.monthName())")
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.ink)
                Text(recap.games == 0
                     ? "No games yet this month"
                     : "\(recap.games) \(recap.games == 1 ? "game" : "games") · \(recap.accuracyText) accuracy")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let change = recap.gamesChangeText ?? recap.accuracyChangeText {
                    Text("\(change) vs \(recap.previousMonthName())")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.navyLink)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .padding(12)
        .pqCard(shadow: false)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens your monthly recap")
    }
}

/// The full recap of one month, with arrows to look at earlier months and a Share button.
struct MonthlyRecapView: View {
    let profile: ProfileViewModel
    var onPractice: () -> Void = {}
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var bigNumberSize: CGFloat = 48
    @State private var month = Date.now

    var body: some View {
        let recap = MonthlyRecap.make(for: month, results: profile.results)
        let months = MonthlyRecap.months(with: profile.results)

        VStack(spacing: 0) {
            HeaderBand(title: "Monthly Recap", onBack: { dismiss() })

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    monthSwitcher(recap: recap, months: months)
                    hero(recap)

                    if recap.games == 0 {
                        Button("Play a game", action: onPractice)
                            .buttonStyle(PrimaryButtonStyle())
                    } else {
                        numbers(recap)
                        highlights(recap)
                        comparison(recap)
                        if let user = session.user {
                            ShareLink(item: ShareableRecap(card: shareData(recap, name: user.name)),
                                      preview: SharePreview("My PolyQuiz \(recap.monthName())", image: Image(.logo))) {
                                Label("Share my recap", systemImage: "square.and.arrow.up")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.navyLink)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
    }

    /// "‹ December 2026 ›" — only months that have games (plus this month).
    private func monthSwitcher(recap: MonthlyRecap, months: [Date]) -> some View {
        let index = months.firstIndex(of: recap.month) ?? 0
        return HStack {
            Button { month = months[index + 1] } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }
            .disabled(index + 1 >= months.count)
            .accessibilityLabel("Earlier month")
            Spacer()
            Text(recap.month.formatted(.dateTime.month(.wide).year()))
                .font(.headline)
                .contentTransition(.numericText())
            Spacer()
            Button { month = months[index - 1] } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }
            .disabled(index == 0)
            .accessibilityLabel("Later month")
        }
        .foregroundStyle(Theme.ink)
        .buttonStyle(.plain)
        .animation(.snappy, value: recap.month)
    }

    /// Navy card with the big number, like the share image.
    private func hero(_ recap: MonthlyRecap) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("YOUR \(recap.monthName().uppercased())")
                .font(.caption.weight(.heavy))
                .foregroundStyle(Theme.cyan)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(recap.games)")
                    .font(.system(size: bigNumberSize, weight: .heavy, design: .rounded))
                    .contentTransition(.numericText())
                Text(recap.games == 1 ? "game played" : "games played")
                    .font(.headline)
            }
            .foregroundStyle(.white)
            Text(recap.headline)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.navy, in: .rect(cornerRadius: Theme.radius))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.outline, lineWidth: Theme.border))
        .accessibilityElement(children: .combine)
    }

    /// The six numbers of the month.
    private func numbers(_ recap: MonthlyRecap) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 160 : 96),
                                     spacing: 10)],
                  spacing: 10) {
            StatTile(value: recap.accuracyText, label: "Accuracy")
            StatTile(value: recap.winRateText, label: "Win rate")
            StatTile(value: "\(recap.activeDays)", label: recap.activeDays == 1 ? "Day played" : "Days played")
            StatTile(value: ProfileViewModel.daysText(recap.longestRun), label: "Days in a row")
            StatTile(value: "\(recap.questions)", label: "Questions")
            StatTile(value: "\(recap.correct)", label: "Correct")
        }
    }

    /// Best category, most played and best game.
    private func highlights(_ recap: MonthlyRecap) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Highlights")
                .font(.title3.bold())
                .foregroundStyle(Theme.ink)
            VStack(spacing: 0) {
                highlightRow(icon: "star", title: "Strongest category",
                             value: recap.bestCategory ?? "Play 2 games in a category")
                Divider()
                highlightRow(icon: "repeat", title: "Most played", value: recap.mostPlayed ?? "–")
                if let best = recap.bestGame {
                    Divider()
                    NavigationLink(value: ProfileRoute.review(best)) {
                        HStack {
                            highlightRow(icon: "trophy", title: "Best game",
                                         value: "\(best.title) · \(best.score)/\(best.total)")
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the game review")
                }
            }
            .padding(.horizontal, 14)
            .pqCard(shadow: false)
        }
    }

    /// One highlight with its icon.
    private func highlightRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color.navyLink)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    /// Changes since the month before.
    @ViewBuilder
    private func comparison(_ recap: MonthlyRecap) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Compared with \(recap.previousMonthName())")
                .font(.title3.bold())
                .foregroundStyle(Theme.ink)
            if recap.previousGames == 0 {
                Text("You didn't play in \(recap.previousMonthName()), so there is nothing to compare yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                AdaptiveStack(spacing: 10) {
                    changeTile(text: recap.gamesChangeText ?? "–",
                               detail: "\(recap.previousGames) → \(recap.games) games",
                               isUp: recap.games >= recap.previousGames)
                    if let accuracyChange = recap.accuracyChangeText, let now = recap.accuracy,
                       let before = recap.previousAccuracy {
                        changeTile(text: accuracyChange,
                                   detail: "\(Int((before * 100).rounded()))% → \(Int((now * 100).rounded()))%",
                                   isUp: now >= before)
                    }
                }
            }
        }
    }

    /// One change with an up or down arrow.
    private func changeTile(text: String, detail: String, isUp: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(text, systemImage: isUp ? "arrow.up.right" : "arrow.down.right")
                .font(.subheadline.bold())
                .foregroundStyle(isUp ? Theme.success : Theme.danger)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pqCard(shadow: false)
        .accessibilityElement(children: .combine)
    }

    private func shareData(_ recap: MonthlyRecap, name: String) -> RecapCardData {
        RecapCardData(name: name, month: recap.month.formatted(.dateTime.month(.wide).year()),
                      games: "\(recap.games)", accuracy: recap.accuracyText,
                      days: "\(recap.activeDays)", best: recap.bestCategory ?? recap.mostPlayed ?? "–",
                      headline: recap.headline)
    }
}

/// What the recap share image shows.
struct RecapCardData: Sendable {
    let name: String
    let month: String
    let games: String
    let accuracy: String
    let days: String
    let best: String
    let headline: String
}

/// The image people get from "Share my recap" (drawn with ImageRenderer, same style as Share my progress).
struct RecapShareCard: View {
    let data: RecapCardData

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(.logo)
                    .resizable()
                    .frame(width: 40, height: 40)
                Text("PolyQuiz")
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(.white)
                Spacer()
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("\(data.name)'s \(data.month)")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                Text(data.headline)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
            }
            HStack(spacing: 10) {
                cardStat(data.games, "Games")
                cardStat(data.accuracy, "Accuracy")
                cardStat(data.days, "Days played")
            }
            Text("Strongest: \(data.best)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.cyan)
        }
        .padding(24)
        .frame(width: 400)
        .background(Theme.navy)
        .overlay(alignment: .bottom) { Theme.cyan.frame(height: 6) }
        .environment(\.colorScheme, .light)
    }

    /// One number on the shared picture.
    private func cardStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline)
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.black.opacity(0.7))
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(.white, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.black, lineWidth: 2))
    }
}

/// Shared as a PNG, drawn only when the share sheet asks for it.
struct ShareableRecap: Transferable {
    let card: RecapCardData

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            await item.pngData()
        }
    }

    @MainActor
    func pngData() -> Data {
        let renderer = ImageRenderer(content: RecapShareCard(data: card))
        renderer.scale = 3
        return renderer.uiImage?.pngData() ?? Data()
    }
}

// MARK: - Activity calendar

/// A month grid on My Progress: the darker a day, the more games were played. Tap a day to list its games.
private struct ActivityCalendarCard: View {
    let results: [GameResult]
    @State private var month = Date.now
    @State private var selectedDay: Date?

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        let days = ActivityCalendar.days(in: month, results: results, calendar: calendar)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button { changeMonth(by: -1) } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Previous month")
                Spacer()
                VStack(spacing: 2) {
                    Text(month.formatted(.dateTime.month(.wide).year()))
                        .font(.headline)
                    Text("\(ProfileViewModel.daysText(ActivityCalendar.activeDays(in: month, results: results, calendar: calendar))) played")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { changeMonth(by: 1) } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
                .disabled(calendar.isDate(month, equalTo: .now, toGranularity: .month))
                .accessibilityLabel("Next month")
            }
            .foregroundStyle(Theme.ink)
            .buttonStyle(.plain)

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(ActivityCalendar.weekdaySymbols(calendar: calendar).enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day { dayCell(day) } else { Color.clear.frame(height: 34) }
                }
            }

            legend

            if let selectedDay {
                selectedGames(on: selectedDay)
            }
        }
        .padding(16)
        .pqCard(shadow: false)
        .animation(.snappy, value: selectedDay)
    }

    /// One day of the calendar; darker means more games.
    private func dayCell(_ day: CalendarDay) -> some View {
        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: day.date) } ?? false
        return Button {
            selectedDay = isSelected ? nil : day.date
        } label: {
            Text("\(calendar.component(.day, from: day.date))")
                .font(.caption.weight(day.games > 0 ? .bold : .regular))
                .foregroundStyle(day.level >= 2 ? .black : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(Self.fill(level: day.level), in: .rect(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isSelected ? Theme.ink : (calendar.isDateInToday(day.date) ? Color.navyLink : .clear),
                                lineWidth: isSelected ? 2 : 1.5)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.date.formatted(.dateTime.day().month(.wide)))
        .accessibilityValue(day.games == 1 ? "1 game" : "\(day.games) games")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private static func fill(level: Int) -> Color {
        switch level {
        case 0:  Theme.muted.opacity(0.6)
        case 1:  Theme.cyan.opacity(0.35)
        case 2:  Theme.cyan.opacity(0.7)
        default: Theme.cyan
        }
    }

    /// Explains the colours: from less to more games.
    private var legend: some View {
        HStack(spacing: 4) {
            Spacer()
            Text("Less").font(.caption2).foregroundStyle(.secondary)
            ForEach(0..<4) { level in
                RoundedRectangle(cornerRadius: 3).fill(Self.fill(level: level)).frame(width: 12, height: 12)
            }
            Text("More").font(.caption2).foregroundStyle(.secondary)
        }
        .accessibilityHidden(true)
    }

    /// The games of the day that was tapped.
    @ViewBuilder
    private func selectedGames(on day: Date) -> some View {
        let games = ActivityCalendar.games(on: day, in: results, calendar: calendar)
        VStack(alignment: .leading, spacing: 8) {
            Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.subheadline.bold())
                .foregroundStyle(Theme.ink)
            if games.isEmpty {
                Text("No games on this day.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(games) { game in
                NavigationLink(value: ProfileRoute.review(game)) {
                    HStack {
                        Text(game.title).font(.footnote.weight(.semibold))
                        Spacer()
                        Text("\(game.score) / \(game.total)").font(.footnote)
                        Image(systemName: "chevron.right").font(.caption2)
                    }
                    .foregroundStyle(Theme.ink)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
            }
        }
        .padding(.top, 4)
    }

    private func changeMonth(by value: Int) {
        guard let next = calendar.date(byAdding: .month, value: value, to: month) else { return }
        month = next
        selectedDay = nil
    }
}

// MARK: - Review my mistakes

/// Every question answered wrongly, grouped by category. "To fix" hides the ones answered
/// correctly in a later game.
struct MistakesView: View {
    let profile: ProfileViewModel
    var onPractice: (String) -> Void = { _ in }
    @State private var viewModel = MistakesViewModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let sections = viewModel.sections(profile.results)
        let all = MistakesViewModel.mistakes(from: profile.results)

        VStack(spacing: 0) {
            HeaderBand(title: "My Mistakes", onBack: { dismiss() })

            List {
                VStack(alignment: .leading, spacing: 10) {
                    PillPicker(options: MistakesViewModel.Filter.allCases, title: \.rawValue,
                               selection: $viewModel.filter.animation(.snappy))
                    Text("\(all.filter { !$0.isFixed }.count) to fix · \(all.filter(\.isFixed).count) fixed in a later game")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 4, trailing: 20))

                if sections.isEmpty {
                    emptyState
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }

                ForEach(sections) { section in
                    Section {
                        ForEach(section.mistakes) { mistake in
                            MistakeRow(mistake: mistake)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                        }
                    } header: {
                        HStack {
                            Label(section.category, systemImage: CategoryIcon.name(for: section.category))
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Button("Practice these") { onPractice(section.category) }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.navyLink)
                                .frame(minHeight: 44)
                                .contentShape(.rect)
                        }
                        .textCase(nil)
                        .padding(.horizontal, 4)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
    }

    /// Shown when there are no mistakes to fix.
    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal")
                .font(.largeTitle)
                .foregroundStyle(Theme.success)
            Text(profile.results.isEmpty ? "No games yet" : "Nothing to fix")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text(profile.results.isEmpty
                 ? "Your wrong answers will appear here after your first game."
                 : "Every question you missed was answered right in a later game.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

/// One wrong answer with the right one.
private struct MistakeRow: View {
    let mistake: Mistake

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(mistake.question)
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if mistake.isFixed {
                    Text("Fixed")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Theme.success, in: .capsule)
                }
            }
            Label("Your answer: \(mistake.yourAnswer)", systemImage: "xmark")
                .foregroundStyle(Theme.danger)
            Label("Correct: \(mistake.correctAnswer)", systemImage: "checkmark")
                .foregroundStyle(Theme.success)
            Text(mistake.playedAt.formatted(.dateTime.day().month(.abbreviated)))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .padding(14)
        .background(Theme.surface, in: .rect(cornerRadius: Theme.radius))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius)
            .stroke(mistake.isFixed ? Theme.outline.opacity(0.3) : Theme.danger, lineWidth: Theme.border))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Public profile

/// Read-only profile of any player: photo, name, role, favourites, stats and badges.
/// No email, settings or game details. Teammates can open it from their own screens, e.g.
/// `NavigationLink { PublicProfileView(userID: player.id) } label: { … }` (Leaderboard, Rooms).
struct PublicProfileView: View {
    let userID: String

    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel = PublicProfileViewModel()

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Player", onBack: { dismiss() })

            ScrollView {
                content
                    .padding(.horizontal, 20)
                    .padding(.vertical, 24)
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
            }
            .refreshable { await viewModel.load(userID: userID) }
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: userID) { await viewModel.load(userID: userID) }
    }

    /// Loading, an error or the profile.
    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 240)
        case .notFound:
            StatusMessage(icon: "person.crop.circle.badge.questionmark", iconColor: Color.navyLink,
                          fill: Theme.highlight, title: "Player not found",
                          message: "This account doesn't exist any more.")
        case .failed:
            StatusMessage(icon: "wifi.exclamationmark", iconColor: Theme.danger,
                          fill: Theme.highlight, title: "Couldn't load this player",
                          message: "Check your connection and pull down to try again.")
        case .loaded(let player):
            VStack(alignment: .leading, spacing: 24) {
                if player.id == session.user?.id {
                    Label("This is how other players see your profile.", systemImage: "eye")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
                identity(player)
                AddFriendButton(userID: player.id, name: player.name, style: .wide)
                stats(player.stats ?? PublicStats())
                badges(player.stats ?? PublicStats())
                if player.id != session.user?.id {
                    ReportUserButton(userID: player.id, name: player.name)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    /// Photo, name, role and favourites.
    private func identity(_ player: PublicPlayer) -> some View {
        VStack(spacing: 8) {
            ProfileAvatar(initial: player.initial, photoURL: player.photoURL, size: 96)
                .padding(.bottom, 4)
            Text(player.name)
                .font(.title2.bold())
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text("\(player.role.title) · \(PublicProfileViewModel.memberSinceText(player.memberSince))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if !player.favouriteCategories.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(player.favouriteCategories, id: \.self) { category in
                        Label(category, systemImage: CategoryIcon.name(for: category))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Theme.cyan.opacity(0.35), in: .capsule)
                            .overlay(Capsule().stroke(Theme.outline.opacity(0.6), lineWidth: 1))
                    }
                }
                .padding(.top, 4)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Favourites: \(player.favouriteCategories.joined(separator: ", "))")
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The player's public stats.
    private func stats(_ stats: PublicStats) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Stats")
            if stats.isHidden {
                Label("This player keeps their stats private.", systemImage: "lock")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .pqCard(shadow: false)
            } else if stats.games == 0 {
                Text("No games played yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .pqCard(shadow: false)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 160 : 96),
                                             spacing: 10)], spacing: 10) {
                    StatTile(value: "\(stats.games)", label: "Games")
                    StatTile(value: stats.winRateText, label: "Win rate")
                    StatTile(value: stats.averageScoreText, label: "Avg score")
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 160 : 72),
                                             spacing: 8)], spacing: 8) {
                    MiniStat(icon: "trophy", value: ProfileViewModel.daysText(stats.bestStreak), label: "Best streak")
                    MiniStat(icon: "questionmark.circle", value: "\(stats.questions)", label: "Questions")
                    MiniStat(icon: "target", value: stats.accuracyText, label: "Accuracy")
                    MiniStat(icon: "star", value: stats.mostPlayed ?? "–", label: "Most played")
                }
            }
        }
    }

    private func badges(_ stats: PublicStats) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Badges")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56, maximum: 72), spacing: 16)],
                      alignment: .leading, spacing: 16) {
                ForEach(stats.badges) { BadgeCircle(badge: $0) }
            }
        }
    }
}

// MARK: - Share my progress

/// What the share image shows.
struct ProgressCardData: Sendable {
    let name: String
    let initial: String
    let games: String
    let winRate: String
    let average: String
    let streak: String
    let mostPlayed: String
}

/// The image people get when the player taps "Share my progress" (drawn with ImageRenderer).
struct ProgressShareCard: View {
    let data: ProgressCardData

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                Image(.logo)
                    .resizable()
                    .frame(width: 44, height: 44)
                Text("PolyQuiz")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(.white)
                Spacer()
            }

            HStack(spacing: 14) {
                Text(data.initial)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(width: 64, height: 64)
                    .background(Theme.cyan, in: .circle)
                    .overlay(Circle().stroke(.black, lineWidth: 2))
                VStack(alignment: .leading, spacing: 2) {
                    Text(data.name)
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                    Text("Most played: \(data.mostPlayed)")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                }
                Spacer()
            }

            HStack(spacing: 10) {
                cardStat(data.games, "Games")
                cardStat(data.winRate, "Win rate")
                cardStat(data.average, "Avg score")
                cardStat(data.streak, "Best streak")
            }
        }
        .padding(24)
        .frame(width: 400)
        .background(Theme.navy)
        .overlay(alignment: .bottom) { Theme.cyan.frame(height: 6) }
        .environment(\.colorScheme, .light)
    }

    /// One number on the shared picture.
    private func cardStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline)
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.black.opacity(0.7))
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(.white, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.black, lineWidth: 2))
    }
}

/// Shared as a PNG. The picture is only drawn when the share sheet asks for it.
struct ShareableProgress: Transferable {
    let card: ProgressCardData

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            await item.pngData()
        }
    }

    @MainActor
    func pngData() -> Data {
        let renderer = ImageRenderer(content: ProgressShareCard(data: card))
        renderer.scale = 3
        return renderer.uiImage?.pngData() ?? Data()
    }
}

/// Round badge with its name.
private struct BadgeCircle: View {
    let badge: ProfileBadge

    var body: some View {
        Image(systemName: badge.icon)
            .font(.title3.weight(.semibold))
            .foregroundStyle(badge.isEarned ? .black : .secondary)
            .frame(width: 56, height: 56)
            .background(badge.isEarned ? Theme.cyan : Theme.muted, in: .circle)
            .overlay(Circle().stroke(Theme.outline, lineWidth: Theme.border))
            .accessibilityElement()
            .accessibilityLabel(badge.title)
            .accessibilityValue(badge.isEarned ? "Earned" : "Not earned yet")
    }
}

/// One game in the history.
private struct HistoryRow: View {
    let result: GameResult

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(result.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.ink)
                Text("Score \(result.score)/\(result.total) · \(result.playedAt.formatted(.dateTime.day().month(.abbreviated)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(result.placeText ?? "Practice")
                .font(result.place == nil ? .caption.weight(.semibold) : .title3.bold())
                .foregroundStyle(result.place == nil ? .secondary : Theme.ink)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 58)
        .pqCard(shadow: false)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows the questions of this game")
    }
}

/// Bold section title with an optional link on the right.
private struct SectionTitle<Accessory: View>: View {
    let title: String
    @ViewBuilder var accessory: Accessory

    init(_ title: String, @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.title = title
        self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            accessory
        }
    }
}

/// Black-and-grey switch like the Sign Up | Log In one, for any list of options.
struct PillPicker<Option: Hashable>: View {
    let options: [Option]
    let title: (Option) -> String
    @Binding var selection: Option

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                let isSelected = selection == option
                Button {
                    selection = option
                } label: {
                    Text(title(option))
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .foregroundStyle(isSelected ? Theme.onSelected : Theme.ink)
                        .background(isSelected ? Theme.selected : .clear,
                                    in: .rect(cornerRadius: Theme.radius - 3))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Theme.muted, in: .rect(cornerRadius: Theme.radius))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius)
                .stroke(Theme.outline, lineWidth: Theme.border)
        )
        .animation(.snappy, value: selection)
    }
}

/// Red button with the hard shadow (Delete account).
struct DangerButtonStyle: ButtonStyle {
    /// Red button that gets darker when pressed.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.danger, in: .rect(cornerRadius: Theme.radius))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.outline, lineWidth: Theme.border))
            .background(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .fill(Theme.shadow)
                    .offset(x: configuration.isPressed ? 0 : Theme.shadowOffset,
                            y: configuration.isPressed ? 0 : Theme.shadowOffset)
            )
            .offset(x: configuration.isPressed ? Theme.shadowOffset : 0,
                    y: configuration.isPressed ? Theme.shadowOffset : 0)
    }
}

/// Puts views in rows and wraps to the next row when there is no room (category chips).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    /// Puts every row under the one before it.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    /// The views that fit next to each other.
    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    /// Splits the views into rows that fit the width.
    private func arrange(_ subviews: Subviews, width maxWidth: CGFloat) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : spacing + size.width
            if rows[rows.count - 1].width + extra > maxWidth, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let added = rows[rows.count - 1].indices.isEmpty ? size.width : spacing + size.width
            rows[rows.count - 1].indices.append(index)
            rows[rows.count - 1].width += added
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}

// MARK: - Previews

#if DEBUG
#Preview("My Progress") {
    NavigationStack { MyProgressView(results: SampleData.results()) }
}

#Preview("Game Review") {
    NavigationStack { GameReviewView(result: SampleData.results()[0]) }
}

#Preview("Change Password") {
    NavigationStack { ChangePasswordView {} }
        .environment(SessionStore.preview)
}

#Preview("Settings") {
    NavigationStack { SettingsView(viewModel: SettingsViewModel()) }
        .environment(SessionStore.preview)
}

#Preview("Dark — My Progress") {
    NavigationStack { MyProgressView(results: SampleData.results()) }
        .preferredColorScheme(.dark)
}
#endif
