//
//  WelcomeView.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yousif Marhoon (202305253)
//  Figma: "Welcome_Yousif_202305253" (node 2:3)
//

import SwiftUI

struct WelcomeView: View {
    @State private var viewModel = SignUpViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                header
                AuthModePicker(selection: $viewModel.mode)
                signUpForm
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
            .frame(maxWidth: 480)          // keeps the form readable on iPad
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 6) {
            Image(.logo)
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)

            wordmark
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("PolyQuiz")
                .accessibilityAddTraits(.isHeader)

            Text("Learn. Compete. Rank up.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    /// "Poly" in navy, "Quiz" in navy on a cyan highlight.
    private var wordmark: some View {
        HStack(spacing: 0) {
            Text("Poly")
            Text("Quiz")
                .padding(.horizontal, 2)
                .background(Theme.cyan)
        }
        .font(.system(size: 36, weight: .heavy, design: .rounded))
        .foregroundStyle(Theme.navy)
    }

    // MARK: - Form

    private var signUpForm: some View {
        VStack(alignment: .leading, spacing: 20) {
            LabeledField("Full name") {
                TextField("Full name", text: $viewModel.fullName)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
            }

            LabeledField("Email") {
                TextField("name@email.com", text: $viewModel.email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            LabeledField("Password") {
                HStack {
                    Group {
                        if viewModel.isPasswordVisible {
                            TextField("Password", text: $viewModel.password)
                        } else {
                            SecureField("Password", text: $viewModel.password)
                        }
                    }
                    .textContentType(.newPassword)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    Button {
                        viewModel.isPasswordVisible.toggle()
                    } label: {
                        Image(systemName: viewModel.isPasswordVisible ? "eye.slash" : "eye")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(viewModel.isPasswordVisible ? "Hide password" : "Show password")
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("I am a…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                RolePicker(selection: $viewModel.role)
            }

            Button("Create Account", action: viewModel.createAccount)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!viewModel.canSubmit)

            Button {
                viewModel.mode = .logIn
            } label: {
                Text("Already have an account? **Log In**")
                    .foregroundStyle(Theme.navy)
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Building blocks

/// Small caption above a bordered input, as in the Figma.
private struct LabeledField<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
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
                        .stroke(Theme.ink, lineWidth: Theme.border)
                )
        }
    }
}

/// The black "Sign Up | Log In" switch.
private struct AuthModePicker: View {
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
                        .foregroundStyle(isSelected ? Color(.systemBackground) : Theme.ink)
                        .background(isSelected ? Theme.ink : .clear,
                                    in: .rect(cornerRadius: Theme.radius - 3))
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
    }
}

/// Player / Quiz Creator / Challenge Host chips.
private struct RolePicker: View {
    @Binding var selection: UserRole

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { chips }
            VStack(alignment: .leading, spacing: 8) { chips }
        }
    }

    @ViewBuilder private var chips: some View {
        ForEach(UserRole.selectableForSignUp, id: \.self) { role in
            let isSelected = selection == role
            Button {
                selection = role
            } label: {
                Text(role.title)
                    .font(.footnote.weight(.semibold))
                    .fixedSize()
                    .padding(.horizontal, 16)
                    .frame(minHeight: 34)
                    .foregroundStyle(isSelected ? Color(.systemBackground) : Theme.ink)
                    .background(isSelected ? Theme.ink : Theme.surface, in: .capsule)
                    .overlay(Capsule().stroke(Theme.ink, lineWidth: Theme.border))
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }
}

/// Navy button with the hard offset shadow used across PolyQuiz.
private struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.navy, in: .rect(cornerRadius: Theme.radius))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .stroke(Theme.ink, lineWidth: Theme.border)
            )
            .background(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .fill(Theme.ink)
                    .offset(x: configuration.isPressed ? 0 : Theme.shadowOffset,
                            y: configuration.isPressed ? 0 : Theme.shadowOffset)
            )
            .offset(x: configuration.isPressed ? Theme.shadowOffset : 0,
                    y: configuration.isPressed ? Theme.shadowOffset : 0)
            .opacity(isEnabled ? 1 : 0.5)
    }
}

#Preview("Light") {
    WelcomeView()
}

#Preview("Dark") {
    WelcomeView()
        .preferredColorScheme(.dark)
}
