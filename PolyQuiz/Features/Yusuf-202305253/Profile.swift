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

import PhotosUI
import SwiftUI

/// Screens that can be opened from the Profile tab.
enum ProfileRoute: Hashable {
    case editProfile
    case settings
    case changePassword
    case progress
    case review(GameResult)
    case notifications
}

// MARK: - Profile

/// The Profile tab: avatar, stats, badges and quiz history.
struct ProfileView: View {
    /// Opens the Practice tab ("Play your first game", "Practice this category").
    var onPlay: () -> Void = {}

    @Environment(SessionStore.self) private var session
    @State private var profile = ProfileViewModel()
    @State private var settings = SettingsViewModel()
    @State private var path: [ProfileRoute] = []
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
            .task(id: session.user?.id) {
                if let user = session.user { await profile.load(for: user) }
            }
            .navigationDestination(for: ProfileRoute.self, destination: destination)
        }
    }

    private var header: some View {
        HeaderBand(title: "Profile") {
            NavigationLink(value: ProfileRoute.notifications) {
                Image(systemName: "bell")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Notifications")
        } trailing: {
            HStack(spacing: 0) {
                NavigationLink(value: ProfileRoute.settings) {
                    Image(systemName: "gearshape")
                        .font(.title3)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel("Settings")

                NavigationLink("Edit", value: ProfileRoute.editProfile)
                    .font(.headline)
                    .frame(minWidth: 44, minHeight: 44)
                    .padding(.horizontal, 6)
            }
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

    private func identity(for user: User) -> some View {
        VStack(spacing: 6) {
            ProfileAvatar(initial: user.initial, photoURL: user.PFP, size: 88)
                .padding(.bottom, 4)
            Text(user.name)
                .font(.title2.bold())
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(user.favouriteCategories.isEmpty
                 ? "No favourite categories yet"
                 : "Favourites: \(user.favouriteCategories.joined(separator: ", "))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// Three tiles in a row; with very large text sizes they wrap onto more rows.
    private var stats: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 160 : 96),
                                     spacing: 10)],
                  spacing: 10) {
            StatTile(value: "\(profile.gamesPlayed)", label: "Games")
            StatTile(value: profile.winRateText, label: "Win rate")
            StatTile(value: profile.averageScoreText, label: "Avg score")
        }
        .redacted(reason: profile.hasLoaded ? [] : .placeholder)
    }

    private var badges: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Badges")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56, maximum: 72), spacing: 16)],
                      alignment: .leading, spacing: 16) {
                ForEach(profile.badges) { BadgeCircle(badge: $0) }
            }
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Quiz history") {
                NavigationLink("View progress", value: ProfileRoute.progress)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.navyLink)
            }

            if !profile.hasLoaded {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else if profile.results.isEmpty {
                EmptyHistoryCard(onPlay: onPlay)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(profile.recentResults) { result in
                        NavigationLink(value: ProfileRoute.review(result)) {
                            HistoryRow(result: result)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func destination(for route: ProfileRoute) -> some View {
        switch route {
        case .editProfile:
            if let user = session.user {
                EditProfileView(user: user) { profile.banner = .profileSaved }
            }
        case .settings:
            SettingsView(viewModel: settings)
        case .changePassword:
            ChangePasswordView { settings.banner = .passwordChanged }
        case .progress:
            MyProgressView(results: profile.results, onPractice: onPlay)
        case .review(let result):
            GameReviewView(result: result, onPractice: onPlay)
        case .notifications:
            NotificationsView()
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
                .overlay(Circle().stroke(Theme.ink, lineWidth: Theme.border))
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

/// Figma 2:452 — change profile picture, username, favourite categories and app language.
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
            HeaderBand(title: "Edit Profile", onBack: { dismiss() })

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

                Section("App language") {
                    Picker("App language", selection: $viewModel.language) {
                        ForEach(AppLanguage.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    VStack(spacing: 16) {
                        Button {
                            isUsernameFocused = false
                            Task {
                                if await viewModel.save(using: session) {
                                    onSaved()
                                    dismiss()
                                }
                            }
                        } label: {
                            LoadingLabel(title: "Save Changes", isLoading: viewModel.isSaving)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(viewModel.isSaving || viewModel.isLoadingPhoto)

                        Button("Cancel") { dismiss() }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 4))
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
                            .overlay(Circle().stroke(Theme.ink, lineWidth: Theme.border))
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

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Settings", onBack: { dismiss() })

            Form {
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

                    LabeledContent("Email") {
                        Text(session.user?.email ?? "")
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    NavigationLink("Change password", value: ProfileRoute.changePassword)
                }

                Section {
                    Toggle(isOn: $viewModel.notificationsOn) {
                        Label("Notifications", systemImage: "bell")
                    }
                    .tint(Color.navyLink)

                    Picker(selection: $viewModel.language) {
                        ForEach(AppLanguage.allCases) { Text($0.rawValue).tag($0) }
                    } label: {
                        Label("Language", systemImage: "globe")
                    }
                    .pickerStyle(.menu)
                } header: {
                    Text("Preferences")
                } footer: {
                    Text("Saved on this device.")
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
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .bannerOverlay($viewModel.banner)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { viewModel.refresh() }
        .sheet(isPresented: $viewModel.isDeleteSheetShown) {
            DeleteAccountSheet(viewModel: viewModel)
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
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

// MARK: - My Progress

/// Figma 27:232 — accuracy chart for a week, month or all time, and scores by category.
struct MyProgressView: View {
    var onPractice: () -> Void = {}
    @State private var viewModel: ProgressViewModel
    @Environment(\.dismiss) private var dismiss

    init(results: [GameResult], onPractice: @escaping () -> Void = {}) {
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

                    SectionTitle("By category")
                    if viewModel.categoryScores.isEmpty {
                        Text("Play a game to see how you do in each category.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(spacing: 18) {
                            ForEach(viewModel.categoryScores) { CategoryBar(score: $0) }
                        }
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
    }

    private var accuracyCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Accuracy")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(viewModel.averageText)
                    .font(.title3.bold())
            }
            .foregroundStyle(Theme.ink)

            AccuracyChart(bars: viewModel.bars)
                .frame(height: 120)
        }
        .padding(16)
        .pqCard(shadow: false)
    }
}

/// Simple bar chart drawn with shapes, so it matches the Figma's outlined bars.
private struct AccuracyChart: View {
    let bars: [ProgressViewModel.Bar]

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            ForEach(bars) { bar in
                VStack(spacing: 6) {
                    GeometryReader { proxy in
                        let height = proxy.size.height * max(bar.accuracy ?? 0, 0.04)
                        VStack {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 4)
                                .fill(bar.isCurrent ? Theme.cyan : Theme.navy)
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.ink, lineWidth: 1))
                                .frame(height: height)
                                .opacity(bar.accuracy == nil ? 0.25 : 1)
                        }
                    }
                    Text(bar.label)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
                .frame(maxWidth: 34)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(bar.label)
                .accessibilityValue(bar.accuracy.map { $0.formatted(.percent.precision(.fractionLength(0))) }
                                    ?? "No games")
            }
        }
    }
}

private struct CategoryBar: View {
    let score: ProgressViewModel.CategoryScore

    private var color: Color {
        score.accuracy >= 0.7 ? Theme.success : score.accuracy >= 0.5 ? Theme.warning : Theme.danger
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(score.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 96, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.muted)
                    Capsule().fill(color)
                        .frame(width: proxy.size.width * score.accuracy)
                }
                .overlay(Capsule().stroke(Theme.ink, lineWidth: 1))
            }
            .frame(height: 10)

            Text(score.accuracy.formatted(.percent.precision(.fractionLength(0))))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(score.name)
        .accessibilityValue(score.accuracy.formatted(.percent.precision(.fractionLength(0))))
    }
}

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
            .overlay(Capsule().stroke(Theme.ink, lineWidth: Theme.border))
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
                .foregroundStyle(Color(.systemBackground))
                .padding(.horizontal, 22)
                .frame(minHeight: 34)
                .background(Theme.ink, in: .capsule)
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
                .stroke(answer.isCorrect ? Theme.ink : Theme.danger, lineWidth: Theme.border)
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
            HeaderBand(title: "Notifications", onBack: { dismiss() })

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        ChipButton(title: "All", isSelected: viewModel.filter == .all) {
                            viewModel.filter = .all
                        }
                        ChipButton(title: "Unread (\(viewModel.unreadCount))",
                                   isSelected: viewModel.filter == .unread) {
                            viewModel.filter = .unread
                        }
                    }
                    .padding(.bottom, 4)

                    if !viewModel.hasLoaded {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                    } else if viewModel.shown.isEmpty {
                        StatusMessage(icon: "bell.slash", iconColor: Theme.ink, fill: Theme.highlight,
                                      title: viewModel.filter == .all ? "No notifications" : "All caught up",
                                      message: "We'll let you know when something happens.")
                            .padding(.top, 40)
                            .frame(maxWidth: .infinity)
                    } else {
                        ForEach(viewModel.shown) { notification in
                            Button {
                                guard let uid = session.user?.id else { return }
                                Task { await viewModel.open(notification, for: uid) }
                            } label: {
                                NotificationCard(notification: notification)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
                .animation(.snappy, value: viewModel.shown)
            }
            .refreshable {
                if let uid = session.user?.id { await viewModel.load(for: uid) }
            }
            .bannerOverlay($viewModel.banner)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            if let uid = session.user?.id { await viewModel.load(for: uid) }
        }
    }
}

private struct NotificationCard: View {
    let notification: AppNotification

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: style.icon)
                .font(.headline)
                .foregroundStyle(style.iconColor)
                .frame(width: 44, height: 44)
                .background(style.fill, in: .circle)
                .overlay(Circle().stroke(Theme.ink, lineWidth: Theme.border))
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
                        .overlay(Circle().stroke(Theme.ink, lineWidth: 1))
                        .frame(width: 9, height: 9)
                }
            }
        }
        .padding(14)
        .pqCard(fill: notification.isRead ? Theme.surface : Theme.highlight, shadow: false)
        .accessibilityElement(children: .combine)
        .accessibilityValue(notification.isRead ? "" : "Unread")
    }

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
        .overlay(Circle().stroke(Theme.ink, lineWidth: Theme.border))
        .accessibilityHidden(true)
    }
}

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

private struct BadgeCircle: View {
    let badge: ProfileBadge

    var body: some View {
        Image(systemName: badge.icon)
            .font(.title3.weight(.semibold))
            .foregroundStyle(badge.isEarned ? .black : .secondary)
            .frame(width: 56, height: 56)
            .background(badge.isEarned ? Theme.cyan : Theme.muted, in: .circle)
            .overlay(Circle().stroke(Theme.ink, lineWidth: Theme.border))
            .accessibilityElement()
            .accessibilityLabel(badge.title)
            .accessibilityValue(badge.isEarned ? "Earned" : "Not earned yet")
    }
}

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

private struct FieldCaption: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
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
                        .foregroundStyle(isSelected ? Color(.systemBackground) : Theme.ink)
                        .background(isSelected ? Theme.ink : .clear,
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
                .stroke(Theme.ink, lineWidth: Theme.border)
        )
        .animation(.snappy, value: selection)
    }
}

/// Red button with the hard shadow (Delete account).
struct DangerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.danger, in: .rect(cornerRadius: Theme.radius))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.ink, lineWidth: Theme.border))
            .background(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .fill(Theme.ink)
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

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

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
