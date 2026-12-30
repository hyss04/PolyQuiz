//
//  Auth.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yusuf Marhoon (202305253)
//  Figma screens: Welcome (2:3), Log In (2:66), Sign-up errors (2:130), Wrong password (27:18),
//  Forgot password (27:86), Reset link sent (27:113), Account pending (27:141).
//  State and logic live in ViewModels/.
//

import SwiftUI
import FirebaseCore

/// Screens that can be pushed on top of the Welcome screen.
enum AuthRoute: Hashable {
    case forgotPassword(email: String)
}

// MARK: - Welcome (Sign Up / Log In)

/// First screen of the app: logo, then a Sign Up or Log In form.
struct WelcomeView: View {
    @State private var mode: AuthMode
    @State private var signUp: SignUpViewModel
    @State private var logIn: LogInViewModel
    @State private var path: [AuthRoute] = []
    /// The wordmark grows and shrinks with the user's text size (HIG: Dynamic Type).
    @ScaledMetric(relativeTo: .largeTitle) private var wordmarkSize: CGFloat = 36
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(mode: AuthMode = .signUp,
         signUp: SignUpViewModel = SignUpViewModel(),
         logIn: LogInViewModel = LogInViewModel()) {
        _mode = State(initialValue: mode)
        _signUp = State(initialValue: signUp)
        _logIn = State(initialValue: logIn)
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 20) {
                    header
                    AuthModePicker(selection: $mode)

                    switch mode {
                    case .signUp:
                        SignUpForm(viewModel: signUp)
                    case .logIn:
                        LogInForm(viewModel: logIn,
                                  onForgotPassword: { path.append(.forgotPassword(email: logIn.email)) })
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? 720 : 480)   // readable on iPad, wider for very large text
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background)
            .toolbar(.hidden, for: .navigationBar)
            .bannerOverlay(mode == .signUp ? $signUp.banner : $logIn.banner)
            .navigationDestination(for: AuthRoute.self) { route in
                switch route {
                case .forgotPassword(let email):
                    ForgotPasswordView(email: email)
                }
            }
        }
    }

    /// Logo, app name and subtitle.
    private var header: some View {
        VStack(spacing: 6) {
            Image(.logo)
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)

            HStack(spacing: 0) {
                Text("Poly")
                    .foregroundStyle(Color.navyWordmark)
                Text("Quiz")
                    .foregroundStyle(Theme.navy)   // navy on the cyan box reads in both modes
                    .padding(.horizontal, 2)
                    .background(Theme.cyan)
            }
            .font(.system(size: wordmarkSize, weight: .heavy, design: .rounded))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("PolyQuiz")
            .accessibilityAddTraits(.isHeader)

            Text("Learn. Compete. Rank up.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Sign Up form

private struct SignUpForm: View {
    @Bindable var viewModel: SignUpViewModel
    @Environment(SessionStore.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            LabeledField("Full name", error: viewModel.fullNameError) {
                TextField("Full name", text: $viewModel.fullName)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
            }

            LabeledField("Email", error: viewModel.emailError) {
                EmailField(text: $viewModel.email)
            }

            // `.oneTimeCode` stops iOS from spotting a "new account" form (password +
            // confirm) and showing its "Use Strong Password" sheet, which takes over
            // the keyboard after the first letter.
            LabeledField("Password", error: viewModel.passwordError) {
                PasswordField(placeholder: "Password",
                              text: $viewModel.password,
                              isVisible: $viewModel.isPasswordVisible,
                              contentType: .oneTimeCode)
            }

            LabeledField("Confirm password", error: viewModel.confirmPasswordError) {
                PasswordField(placeholder: "Re-enter password",
                              text: $viewModel.confirmPassword,
                              isVisible: $viewModel.isConfirmPasswordVisible,
                              contentType: .oneTimeCode)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("I am a…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { roleChips }
                    VStack(alignment: .leading, spacing: 8) { roleChips }
                }
            }

            TermsAgreement(isAccepted: $viewModel.hasAcceptedTerms,
                           error: viewModel.termsError,
                           onRead: { viewModel.isTermsShown = true })

            Button {
                Task { await viewModel.createAccount(using: session) }
            } label: {
                LoadingLabel(title: "Create Account", isLoading: viewModel.isLoading)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(viewModel.isLoading)
        }
        .sheet(isPresented: $viewModel.isTermsShown) {
            TermsView(onAgree: viewModel.agreeToTerms)
        }
    }

    @ViewBuilder private var roleChips: some View {
        ForEach(UserRole.selectableForSignUp, id: \.self) { role in
            ChipButton(title: role.title, isSelected: viewModel.role == role) {
                viewModel.role = role
            }
        }
    }
}

// MARK: - Log In form

private struct LogInForm: View {
    @Bindable var viewModel: LogInViewModel
    @Environment(SessionStore.self) private var session
    let onForgotPassword: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            LabeledField("Email", error: viewModel.emailError) {
                EmailField(text: $viewModel.email)
            }

            VStack(alignment: .trailing, spacing: 10) {
                LabeledField("Password", error: viewModel.passwordError) {
                    PasswordField(placeholder: "Password",
                                  text: $viewModel.password,
                                  isVisible: $viewModel.isPasswordVisible)
                }
                Button("Forgot password?", action: onForgotPassword)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.navyLink)
                    .frame(minHeight: 44)                  // HIG: at least 44 pt to tap
                    .contentShape(.rect)
            }

            Button {
                Task { await viewModel.logIn(using: session) }
            } label: {
                LoadingLabel(title: "Log In", isLoading: viewModel.isLoading)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(viewModel.isLoading)

            // No "New here? Sign Up" link: the Sign Up tab at the top already does this (DC-22).
        }
    }
}

// MARK: - Terms of Service

/// "☐ I agree to the Terms of Service" under the Sign Up form. The link opens the full terms.
private struct TermsAgreement: View {
    @Binding var isAccepted: Bool
    let error: String?
    let onRead: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Button {
                    isAccepted.toggle()
                } label: {
                    Image(systemName: isAccepted ? "checkmark.square.fill" : "square")
                        .font(.title3)
                        .foregroundStyle(isAccepted ? Color.navyLink : (error == nil ? Theme.ink : Theme.danger))
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)   // HIG: 44 pt to tap
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("I agree to the Terms of Service")
                .accessibilityValue(isAccepted ? "Checked" : "Not checked")
                .accessibilityAddTraits(.isToggle)

                // The words "Terms of Service" are a link that opens the terms (handled below).
                Text("I agree to the **[Terms of Service](polyquiz://terms)** and the privacy rules in them.")
                    .font(.footnote)
                    .foregroundStyle(Theme.ink)
                    .tint(Color.navyLink)
                    .environment(\.openURL, OpenURLAction { _ in
                        onRead()
                        return .handled
                    })
            }
            .animation(.snappy, value: isAccepted)

            if let error {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(Theme.danger)
            }
        }
        .animation(.snappy, value: error)
    }
}

/// The full Terms of Service, shown as a sheet from Sign Up. "I Agree" ticks the box.
struct TermsView: View {
    var onAgree: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Last updated \(TermsOfService.lastUpdated)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ForEach(TermsOfService.sections) { section in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(section.title)
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                                .accessibilityAddTraits(.isHeader)
                            Text(section.text)
                                .font(.subheadline)
                                .foregroundStyle(Theme.ink.opacity(0.85))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.background)
            .navigationTitle("Terms of Service")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let onAgree {
                    Button("I Agree", action: onAgree)
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .frame(maxWidth: 640)
                        .background(.bar)
                }
            }
        }
    }
}

// MARK: - Forgot password / Reset link sent

struct ForgotPasswordView: View {
    @State private var viewModel: ForgotPasswordViewModel
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    init(email: String = "") {
        _viewModel = State(initialValue: ForgotPasswordViewModel(email: email))
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(title: "Reset Password", onBack: { dismiss() })

            ScrollView {
                VStack(spacing: 28) {
                    if let sentTo = viewModel.sentTo {
                        sentContent(sentTo)
                    } else {
                        requestContent
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 48)
                .padding(.bottom, 24)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .bannerOverlay($viewModel.banner)     // sits just under the header, as in the Figma
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
    }

    /// Figma 27:86 — ask for the email.
    private var requestContent: some View {
        VStack(spacing: 28) {
            StatusMessage(icon: "envelope",
                          iconColor: Color.navyLink,
                          fill: Theme.highlight,
                          title: "Forgot your password?",
                          message: "Enter the email you signed up with and we will send you a link to reset it.")

            LabeledField("Email", error: viewModel.emailError) {
                EmailField(text: $viewModel.email)
            }

            Button {
                Task { await viewModel.sendResetLink(using: session) }
            } label: {
                LoadingLabel(title: "Send reset link", isLoading: viewModel.isLoading)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(viewModel.isLoading)
        }
    }

    /// Figma 27:113 — confirmation after the link was sent.
    private func sentContent(_ email: String) -> some View {
        VStack(spacing: 28) {
            StatusMessage(icon: "checkmark",
                          iconColor: .white,
                          fill: Theme.success,
                          title: "Check your inbox",
                          message: "We sent a reset link to \(email). It expires in 30 minutes.")

            VStack(spacing: 16) {
                Button("Back to Log In") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())

                Button("Resend link") {
                    Task { await viewModel.sendResetLink(using: session) }
                }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.navyLink)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
        }
    }
}

// MARK: - Account pending approval

/// Figma 27:141 — shown while a Quiz Creator or Challenge Host account waits for an admin.
struct AccountPendingView: View {
    let onBackToLogIn: () -> Void
    let onContinueAsPlayer: () async -> Void
    @State private var isSwitching = false

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                StatusMessage(icon: "clock",
                              iconColor: Theme.ink,
                              fill: Theme.warning,
                              title: "Waiting for admin approval",
                              message: "Quiz Creator and Challenge Host accounts are reviewed by an admin. We will notify you as soon as your account is approved.")

                HStack(spacing: 12) {
                    Image(systemName: "envelope")
                        .font(.title3)
                        .foregroundStyle(Color.navyLink)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Request sent")
                            .font(.subheadline.weight(.semibold))
                        Text("Usually reviewed within 24 hours")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .pqCard(fill: Theme.highlight, shadow: false)
                .accessibilityElement(children: .combine)

                VStack(spacing: 14) {
                    Button("Back to Log In", action: onBackToLogIn)
                        .buttonStyle(PrimaryButtonStyle())
                    Button {
                        Task {
                            isSwitching = true
                            await onContinueAsPlayer()
                            isSwitching = false
                        }
                    } label: {
                        LoadingLabel(title: "Continue as Player", isLoading: isSwitching)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(isSwitching)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 120)
            .padding(.bottom, 24)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - Banned account

/// Shown instead of the app while an admin has banned the account. The ban is followed live, so the
/// app opens again by itself when an admin lifts it.
struct AccountBannedView: View {
    let onLogOut: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                StatusMessage(icon: "nosign",
                              iconColor: .white,
                              fill: Theme.danger,
                              title: "Your account is banned",
                              message: "An admin banned this account, so you can't use PolyQuiz with it. If you think this is a mistake, ask an admin to look at it again. Your games and profile are kept.")

                Button("Back to Log In", action: onLogOut)
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(.horizontal, 20)
            .padding(.top, 120)
            .padding(.bottom, 24)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - Small pieces used only by the forms above

/// Button text that turns into a spinner while Firebase is working.
struct LoadingLabel: View {
    let title: String
    let isLoading: Bool

    var body: some View {
        ZStack {
            Text(title).opacity(isLoading ? 0 : 1)
            if isLoading {
                ProgressView().tint(.white)
            }
        }
        .accessibilityLabel(isLoading ? "Please wait" : title)
    }
}

/// Email field with the right keyboard and no autocorrect.
struct EmailField: View {
    @Binding var text: String

    var body: some View {
        TextField("name@email.com", text: $text)
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }
}

// MARK: - Auth building blocks

/// A row that becomes a column at the largest (accessibility) text sizes, so words are not broken into
/// pieces like "Decem-ber" (HIG: Dynamic Type — change the layout when text gets very large).
struct AdaptiveStack<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: .center, spacing: spacing))
        layout { content }
            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil, alignment: .leading)
    }
}

/// Which tab of the Sign Up / Log In switch is selected.
enum AuthMode: String, CaseIterable, Identifiable {
    case signUp = "Sign Up"
    case logIn = "Log In"

    var id: Self { self }
}

/// Small caption above a bordered input, with an optional red error underneath.
struct LabeledField<Content: View>: View {
    let title: String
    let error: String?
    @ViewBuilder var content: Content

    init(_ title: String, error: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.error = error
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(.secondary)
            content
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .background(Theme.surface, in: .rect(cornerRadius: Theme.radius))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.radius)
                        .stroke(error == nil ? Theme.outline : Theme.danger, lineWidth: Theme.border)
                )
                .accessibilityHint(error ?? "")
            if let error {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(Theme.danger)
            }
        }
        .animation(.snappy, value: error)
    }
}

/// Password input with a show / hide eye button.
struct PasswordField: View {
    let placeholder: String
    @Binding var text: String
    @Binding var isVisible: Bool
    // Plain `.password` by default, never `.newPassword`: that makes iOS show its
    // "Use Strong Password" sheet, which takes the keyboard after the first letter.
    var contentType: UITextContentType = .password

    var body: some View {
        HStack {
            Group {
                if isVisible {
                    TextField(placeholder, text: $text)
                } else {
                    SecureField(placeholder, text: $text)
                }
            }
            .textContentType(contentType)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()

            Button {
                isVisible.toggle()
            } label: {
                Image(systemName: isVisible ? "eye.slash" : "eye")
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 44, minHeight: 44)   // HIG: at least 44 × 44 pt; grows with large text
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isVisible ? "Hide password" : "Show password")
        }
    }
}

/// The black "Sign Up | Log In" switch.
struct AuthModePicker: View {
    @Binding var selection: AuthMode

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AuthMode.allCases) { mode in
                let isSelected = selection == mode
                Button {
                    withAnimation(.snappy) { selection = mode }
                } label: {
                    Text(mode.rawValue)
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
    }
}

/// Rounded chip with a black outline; filled black when selected.
struct ChipButton: View {
    let title: String
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .fixedSize()
                .padding(.horizontal, 16)
                .frame(minHeight: 34)
                .foregroundStyle(isSelected ? Theme.onSelected : Theme.ink)
                .background(isSelected ? Theme.selected : Theme.surface, in: .capsule)
                .overlay(Capsule().stroke(Theme.outline, lineWidth: Theme.border))
                .padding(.vertical, 5)                 // 34 pt chip + 10 pt = 44 pt to tap (HIG)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Navy header with a cyan underline (Reset Password, Settings, Profile, …).
/// Optional buttons can sit on the left (usually Back) and on the right.
struct HeaderBand<Leading: View, Trailing: View>: View {
    let title: String
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        ZStack {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(.white)
                .lineLimit(1)
                .padding(.horizontal, 96)          // keeps long titles clear of the buttons
                .accessibilityAddTraits(.isHeader)

            HStack(spacing: 0) {
                leading
                Spacer()
                trailing
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 68)
        .background(Theme.navy.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) {
            Theme.cyan.frame(height: 4)
        }
    }
}

extension HeaderBand where Leading == HeaderBackButton?, Trailing == EmptyView {
    /// Title with an optional Back button.
    init(title: String, onBack: (() -> Void)? = nil) {
        self.init(title: title,
                  leading: { if let onBack { HeaderBackButton(action: onBack) } },
                  trailing: { EmptyView() })
    }
}

/// The white chevron in the top-left of a HeaderBand.
struct HeaderBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.title3.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .accessibilityLabel("Back")
    }
}

/// Big round icon with a title and a short explanation underneath.
struct StatusMessage: View {
    let icon: String
    let iconColor: Color
    let fill: Color
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(iconColor)
                .frame(width: 96, height: 96)
                .background(fill, in: .circle)
                .background(Theme.surface, in: .circle)   // solid layer so the shadow doesn't show through
                .overlay(Circle().stroke(Theme.outline, lineWidth: Theme.border))
                .background(
                    Circle()
                        .fill(Theme.shadow)
                        .offset(x: Theme.shadowOffset, y: Theme.shadowOffset)
                )
                .accessibilityHidden(true)

            Text(title)
                .font(.title2.bold())
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
        }
    }
}

/// Red or green message card with a hard shadow.
struct BannerView: View {
    let banner: Banner

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(banner.title)
                .font(.subheadline.bold())
            Text(banner.message)
                .font(.caption)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .pqCard(fill: banner.kind == .error ? Theme.danger : Theme.success)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Shows a banner at the top of the screen and hides it again after a few seconds.
    func bannerOverlay(_ banner: Binding<Banner?>, topPadding: CGFloat = 8) -> some View {
        overlay(alignment: .top) {
            if let current = banner.wrappedValue {
                BannerView(banner: current)
                    .padding(.horizontal, 20)
                    .padding(.top, topPadding)
                    .frame(maxWidth: 480)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .onTapGesture { banner.wrappedValue = nil }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint("Double-tap to close")
                    .task(id: current) {
                        AccessibilityNotification.Announcement(current.title).post()
                        // If the task is cancelled (e.g. during a screen change), keep the banner
                        // instead of hiding it at once; it restarts when the view shows again.
                        guard (try? await Task.sleep(for: .seconds(4))) != nil else { return }
                        banner.wrappedValue = nil
                    }
            }
        }
        .animation(.snappy, value: banner.wrappedValue)
    }
}

// MARK: - Colours

extension Color {
    /// Navy text and icons are hard to read on black, so they turn cyan in dark mode.
    /// Used for links, outline-button text and icons on the auth and profile screens.
    static let navyLink = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(Theme.cyan) : UIColor(Theme.navy)
    })

    /// The "Poly" half of the wordmark: navy in light mode, white in dark mode.
    static let navyWordmark = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? .white : UIColor(Theme.navy)
    })
}

/// Navy button with the hard offset shadow used across PolyQuiz.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        PressableButtonBody(configuration: configuration,
                            fill: Theme.action,
                            textColor: .white,
                            isEnabled: isEnabled)
    }
}

/// White button with a black outline and the same hard shadow.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        PressableButtonBody(configuration: configuration,
                            fill: Theme.surface,
                            textColor: Color.navyLink,
                            isEnabled: isEnabled)
    }
}

/// The look shared by both button styles: the button sinks into its shadow when pressed.
private struct PressableButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let fill: Color
    let textColor: Color
    let isEnabled: Bool

    var body: some View {
        let offset = configuration.isPressed ? Theme.shadowOffset : 0
        configuration.label
            .font(.headline)
            .foregroundStyle(textColor)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)                 // room for two lines at large text sizes
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(fill, in: .rect(cornerRadius: Theme.radius))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .stroke(Theme.outline, lineWidth: Theme.border)
            )
            .background(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .fill(Theme.shadow)
                    .offset(x: Theme.shadowOffset - offset, y: Theme.shadowOffset - offset)
            )
            .offset(x: offset, y: offset)
            .opacity(isEnabled ? 1 : 0.5)
    }
}

// MARK: - Previews

extension SessionStore {
    /// A session for Xcode previews (previews don't run the app delegate that sets up Firebase).
    static var preview: SessionStore {
        if FirebaseApp.app() == nil { FirebaseApp.configure() }
        return SessionStore()
    }
}

#Preview("Sign Up") {
    WelcomeView()
        .environment(SessionStore.preview)
}

#Preview("Sign Up — errors") {
    let viewModel = SignUpViewModel()
    viewModel.fullName = "Hussain Alaali"
    viewModel.email = "hussain@poly"
    viewModel.password = "1234"
    viewModel.confirmPassword = "12345"
    viewModel.validate()
    return WelcomeView(signUp: viewModel)
        .environment(SessionStore.preview)
}

#Preview("Log In — wrong password") {
    let viewModel = LogInViewModel()
    viewModel.email = "hussain@poly.edu"
    viewModel.password = "12345678"
    viewModel.showLoginFailed()
    return WelcomeView(mode: .logIn, logIn: viewModel)
        .environment(SessionStore.preview)
}

#Preview("Forgot password") {
    NavigationStack { ForgotPasswordView(email: "hussain@poly.edu") }
        .environment(SessionStore.preview)
}

#Preview("Account pending") {
    AccountPendingView(onBackToLogIn: {}, onContinueAsPlayer: {})
}

#Preview("Dark") {
    WelcomeView()
        .environment(SessionStore.preview)
        .preferredColorScheme(.dark)
}
