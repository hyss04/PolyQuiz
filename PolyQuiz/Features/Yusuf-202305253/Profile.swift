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

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                header

                ScrollView {
                    if let user = session.user {
                        content(for: user)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 24)
                            .frame(maxWidth: 600)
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

    private func content(for user: User) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(spacing: 6) {
                InitialAvatar(initial: user.initial, size: 72)
                    .padding(.bottom, 4)
                Text(user.name)
                    .font(.title2.bold())
                    .foregroundStyle(Theme.ink)
                Text(user.favouriteCategories.isEmpty
                     ? "No favourite categories yet"
                     : "Favourites: \(user.favouriteCategories.joined(separator: ", "))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 10) {
                StatTile(value: "\(profile.gamesPlayed)", label: "Games")
                StatTile(value: profile.winRateText, label: "Win rate")
                StatTile(value: profile.averageScoreText, label: "Avg score")
            }
            .redacted(reason: profile.hasLoaded ? [] : .placeholder)

            VStack(alignment: .leading, spacing: 12) {
                SectionTitle("Badges")
                HStack(spacing: 16) {
                    ForEach(profile.badges) { BadgeCircle(badge: $0) }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                SectionTitle("Quiz history") {
                    NavigationLink("View progress", value: ProfileRoute.progress)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.profileLink)
                }

                if !profile.hasLoaded {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else if profile.results.isEmpty {
                    EmptyHistoryCard(onPlay: onPlay)
                } else {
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

/// Figma 2:452 — change username, favourite categories and app language.
struct EditProfileView: View {
    let onSaved: () -> Void
    @State private var viewModel: EditProfileViewModel
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    init(user: User, onSaved: @escaping () -> Void) {
        _viewModel = State(initialValue: EditProfileViewModel(user: user))
        self.onSaved = onSaved
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Edit Profile", onBack: { dismiss() })

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(spacing: 10) {
                        InitialAvatar(initial: initial, size: 96)
                        // Profile pictures come with Cloudinary in a later sprint.
                        Button("Change photo") {}
                            .font(.subheadline.weight(.semibold))
                            .disabled(true)              // greyed out until then
                            .accessibilityHint("Profile pictures are coming soon")
                    }
                    .frame(maxWidth: .infinity)

                    LabeledField("Username", error: viewModel.usernameError) {
                        TextField("Username", text: $viewModel.username)
                            .textContentType(.nickname)
                            .submitLabel(.done)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        FieldCaption("Favourite categories")
                        FlowLayout(spacing: 8) {
                            ForEach(QuizCategory.all, id: \.self) { category in
                                ChipButton(title: category,
                                           isSelected: viewModel.favourites.contains(category)) {
                                    viewModel.toggle(category)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        FieldCaption("App language")
                        PillPicker(options: AppLanguage.allCases, title: \.rawValue,
                                   selection: $viewModel.language)
                    }

                    VStack(spacing: 16) {
                        Button {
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
                        .disabled(viewModel.isSaving)

                        Button("Cancel") { dismiss() }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    .padding(.top, 8)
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

    private var initial: String {
        viewModel.username.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "?"
    }
}

// MARK: - Settings

/// Figma 27:463 — account details, preferences, log out and delete account.
struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Settings", onBack: { dismiss() })

            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 0) {
                        SettingsRow("Username") { valueText(session.user?.name ?? "") }
                        Divider()
                        SettingsRow("Email") { valueText(session.user?.email ?? "") }
                        Divider()
                        NavigationLink(value: ProfileRoute.changePassword) {
                            SettingsRow("Change password") { chevron }
                        }
                        .buttonStyle(.plain)
                        Divider()
                        SettingsRow("Notifications") {
                            Toggle("Notifications", isOn: $viewModel.notificationsOn)
                                .labelsHidden()
                                .tint(Theme.navy)
                        }
                        Divider()
                        SettingsRow("Language") {
                            Picker("Language", selection: $viewModel.language) {
                                ForEach(AppLanguage.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .pickerStyle(.menu)
                            .tint(.secondary)
                        }
                    }
                    .padding(.horizontal, 16)
                    .pqCard(shadow: false)

                    VStack(spacing: 0) {
                        Button {
                            session.logOut()
                        } label: {
                            DangerRow(title: "Log out", icon: "chevron.left")
                        }
                        Divider()
                        Button {
                            viewModel.askToDelete()
                        } label: {
                            DangerRow(title: "Delete account", icon: "trash")
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                    .pqCard(shadow: false)

                    Text("PolyQuiz v\(appVersion) · Bahrain Polytechnic")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .bannerOverlay($viewModel.banner)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { viewModel.refresh() }
        .sheet(isPresented: $viewModel.isDeleteSheetShown) {
            DeleteAccountSheet(viewModel: viewModel)
        }
    }

    private func valueText(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
}

/// One line of the Settings card: a label on the left, anything on the right.
private struct SettingsRow<Accessory: View>: View {
    let title: String
    @ViewBuilder var accessory: Accessory

    init(_ title: String, @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.accessory = accessory()
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            accessory
        }
        .frame(minHeight: 56)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

private struct DangerRow: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(title)
            Spacer()
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Theme.danger)
        .frame(minHeight: 56)
        .contentShape(.rect)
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

extension Color {
    /// Navy links are hard to read on black, so links turn cyan in dark mode.
    static let profileLink = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(Theme.cyan) : UIColor(Theme.navy)
    })
}

/// Round avatar with the first letter of the name (photos come later with Cloudinary).
struct InitialAvatar: View {
    let initial: String
    var size: CGFloat = 72

    var body: some View {
        Text(initial)
            .font(.system(size: size * 0.45, weight: .bold, design: .rounded))
            .foregroundStyle(Theme.ink)
            .frame(width: size, height: size)
            .background(Theme.highlight, in: .circle)
            .background(Theme.surface, in: .circle)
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
