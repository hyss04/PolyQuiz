//
//  AuthValidationTests.swift
//  PolyQuizTests — Yusuf (202305253), Feature 1
//

import Testing
@testable import PolyQuiz

struct AuthValidationTests {
    @Test(arguments: ["yusuf@polytechnic.bh", "a.b+c@mail.co", "  player@polyquiz.test "])
    func acceptsValidEmails(_ email: String) {
        #expect(AuthValidation.emailError(for: email) == nil)
    }

    @Test func emptyEmail() {
        #expect(AuthValidation.emailError(for: "   ") == "Enter your email address")
    }

    @Test(arguments: ["test@poly", "no-at-sign.com", "@mail.com", "a@b.c"])
    func rejectsBadEmails(_ email: String) {
        #expect(AuthValidation.emailError(for: email) == "Enter a valid email address")
    }

    @Test func signUpWithEmptyFormShowsEveryError() {
        let form = SignUpViewModel()
        #expect(form.validate() == false)
        #expect(form.fullNameError == "Enter your full name")
        #expect(form.emailError == "Enter your email address")
        #expect(form.passwordError == "At least 8 characters")
        #expect(form.confirmPasswordError == "Re-enter your password")
        #expect(form.banner == .fixFields)
    }

    @Test func signUpPasswordsMustMatch() {
        let form = SignUpViewModel()
        form.fullName = "Yusuf"
        form.email = "yusuf@polyquiz.test"
        form.password = "Secret123"
        form.confirmPassword = "Secret124"
        #expect(form.validate() == false)
        #expect(form.confirmPasswordError == "Passwords don't match")

        form.confirmPassword = "Secret123"
        #expect(form.validate() == true)
        #expect(form.banner == nil)
    }

    @Test func errorClearsOnlyWhenTextChanges() {
        let form = SignUpViewModel()
        form.validate()
        form.email = ""                       // same value: error stays
        #expect(form.emailError != nil)
        form.email = "y"                      // new value: error clears
        #expect(form.emailError == nil)
    }

    @Test func logInNeedsEmailAndPassword() {
        let form = LogInViewModel()
        #expect(form.validate() == false)
        form.fill(with: DemoAccount.all[0])
        #expect(form.validate() == true)
    }

    @Test func creatorAndHostNeedApproval() {
        #expect(UserRole.QuizCreator.needsAdminApproval)
        #expect(UserRole.ChallengeHost.needsAdminApproval)
        #expect(!UserRole.Player.needsAdminApproval)
    }
}

struct ChangePasswordTests {
    @Test func newPasswordNeedsEightCharactersAndANumber() {
        let form = ChangePasswordViewModel()
        form.currentPassword = "OldPass1"
        form.newPassword = "abcdefgh"
        form.confirmPassword = "abcdefgh"
        #expect(form.validate() == false)
        #expect(form.newError == ChangePasswordViewModel.rule)
    }

    @Test func newPasswordMustBeDifferent() {
        let form = ChangePasswordViewModel()
        form.currentPassword = "Player123"
        form.newPassword = "Player123"
        form.confirmPassword = "Player123"
        #expect(form.validate() == false)
        #expect(form.newError == "Choose a different password from your current one")
    }

    @Test func validChange() {
        let form = ChangePasswordViewModel()
        form.currentPassword = "Player123"
        form.newPassword = "NewPass99"
        form.confirmPassword = "NewPass99"
        #expect(form.validate() == true)
    }
}
