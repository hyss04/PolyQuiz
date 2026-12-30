//
//  SessionStore.swift
//  PolyQuiz
//
//  Feature 1: Registration and Login — Yusuf (202305253)
//
//  The logged-in user for the whole app. ContentView creates one and shares it with
//  every screen through the environment:
//
//      @Environment(SessionStore.self) private var session
//      session.user?.name
//
//  Firebase Auth checks the email and password; the rest of the profile
//  (name, role, status, …) lives in Firestore at users/{uid}.
//

import Foundation
import Observation
import FirebaseAuth
import FirebaseFirestore

/// Who is logged in. Every screen reads it with `@Environment`.
@Observable
final class SessionStore {
    /// The three states the app can start in.
    enum State: Equatable {
        case loading        // checking whether someone is already logged in
        case signedOut
        case signedIn(User)
    }

    private(set) var state: State = .loading { didSet { watchProfile() } }

    /// The logged-in user, or nil when nobody is logged in.
    var user: User? {
        if case .signedIn(let user) = state { return user }
        return nil
    }

    private let auth = Auth.auth()
    private let users = Firestore.firestore().collection("users")
    private var listener: AuthStateDidChangeListenerHandle?
    @ObservationIgnored private var profileListener: ListenerRegistration?
    @ObservationIgnored private var watchedID: String?

    /// True while signUp / logIn are running, so the listener below doesn't load the
    /// profile a second time (or before sign-up has saved it).
    private var isAuthenticating = false

    init() {
        // Firebase keeps the user logged in between launches; this fires once at start
        // and again every time someone logs in or out.
        listener = auth.addStateDidChangeListener { [weak self] _, firebaseUser in
            Task { @MainActor in
                await self?.handleAuthChange(firebaseUser)
            }
        }
    }

    // MARK: - Actions

    /// Creates the Firebase account and the user's profile document.
    /// The role decides the status: Quiz Creator / Challenge Host wait for an admin.
    /// `termsAcceptedAt` records when the user agreed to the Terms of Service.
    func signUp(name: String, email: String, password: String, role: UserRole,
                termsAcceptedAt: Date = .now) async throws {
        isAuthenticating = true
        defer { isAuthenticating = false }

        let result = try await auth.createUser(withEmail: email, password: password)
        let newUser = User(id: result.user.uid,
                        name: name,
                        email: email,
                        userRole: role,
                        status: role.needsAdminApproval ? .pending : .approved,
                        termsAcceptedAt: termsAcceptedAt)
        do {
            try await save(newUser)
        } catch {
            // Don't leave a login without a profile behind: undo it so the user can retry.
            try? await result.user.delete()
            throw error
        }
        // Ask the user to confirm their email (not for made-up @polyquiz.test test addresses).
        if !Self.isDemoEmail(email) {
            try? await result.user.sendEmailVerification()
        }
        state = .signedIn(newUser)
    }

    func logIn(email: String, password: String) async throws {
        isAuthenticating = true
        defer { isAuthenticating = false }

        let result = try await auth.signIn(withEmail: email, password: password)
        state = .signedIn(try await loadProfile(for: result.user))
    }

    func sendPasswordReset(to email: String) async throws {
        try await auth.sendPasswordReset(withEmail: email)
    }

    func logOut() {
        try? auth.signOut()
        WidgetBridge.clear()
        Task { await ReminderService.shared.removeAll() }
        state = .signedOut
    }

    /// A pending Quiz Creator / Challenge Host can start playing straight away as a Player.
    func continueAsPlayer() async throws {
        guard var user else { return }
        user.requestedRole = user.userRole      // the admin can still approve it while they play
        user.userRole = .Player
        user.status = .approved
        try await save(user)
        state = .signedIn(user)
    }

    // MARK: - Profile (Feature 2)

    /// Saves a new username, favourite categories and profile picture address (Edit Profile).
    /// `photoURL` nil = no picture (the initial-letter avatar is shown).
    func updateProfile(name: String, favouriteCategories: [String], photoURL: String?) async throws {
        guard var user else { return }
        user.name = name
        user.favouriteCategories = favouriteCategories
        user.PFP = photoURL
        try await save(user)
        state = .signedIn(user)
    }

    /// Asks the admins for a bigger role, or takes the request back (nil). The role itself only
    /// changes when an admin approves it: the Firestore rules don't let users change their own role.
    func requestRole(_ role: UserRole?) async throws {
        guard var user else { return }
        let document = users.document(user.id)
        let value: Any = role?.rawValue ?? FieldValue.delete()
        try await withTimeout(seconds: 10) { try await document.updateData(["requestedRole": value]) }
        user.requestedRole = role
        state = .signedIn(user)
    }

    /// Firebase only lets a user change their password if they logged in recently,
    /// so the current password is checked again first.
    func changePassword(current: String, new: String) async throws {
        let firebaseUser = try await reauthenticate(password: current)
        try await firebaseUser.updatePassword(to: new)
    }

    /// Deletes the profile data, then the login itself, and returns to the Welcome screen.
    func deleteAccount(password: String) async throws {
        let firebaseUser = try await reauthenticate(password: password)
        try await ProfileService().deleteAllData(for: firebaseUser.uid)
        try await firebaseUser.delete()
        WidgetBridge.clear()
        await ReminderService.shared.removeAll()
        state = .signedOut
    }

    // MARK: - Email (verification and change)

    /// Whether the logged-in user has clicked the link in the verification email.
    private(set) var isEmailVerified = false

    /// Demo accounts use made-up @polyquiz.test addresses that can't receive email.
    static func isDemoEmail(_ email: String) -> Bool {
        email.lowercased().hasSuffix("@polyquiz.test")
    }

    /// Asks Firebase again (the user may have just clicked the link in another app).
    func refreshEmailStatus() async {
        guard let firebaseUser = auth.currentUser else { return }
        try? await firebaseUser.reload()
        isEmailVerified = auth.currentUser?.isEmailVerified ?? false
    }

    func sendVerificationEmail() async throws {
        guard let firebaseUser = auth.currentUser else { return }
        try await firebaseUser.sendEmailVerification()
    }

    /// Sends a link to the new address. The email only changes after the user clicks it
    /// (Firebase then asks them to log in again); `loadProfile` copies the new address
    /// into Firestore the next time they log in.
    func changeEmail(to newEmail: String, password: String) async throws {
        let firebaseUser = try await reauthenticate(password: password)
        try await firebaseUser.sendEmailVerification(beforeUpdatingEmail: newEmail)
    }

    private func reauthenticate(password: String) async throws -> FirebaseAuth.User {
        guard let firebaseUser = auth.currentUser, let email = firebaseUser.email else {
            throw NSError(domain: AuthErrorDomain, code: AuthErrorCode.userNotFound.rawValue)
        }
        let credential = EmailAuthProvider.credential(withEmail: email, password: password)
        try await firebaseUser.reauthenticate(with: credential)
        return firebaseUser
    }

    // MARK: - Firestore

    /// Follows my own users/{uid} document, so a new role, an approval or a suspension by an
    /// admin works straight away, without logging in again.
    private func watchProfile() {
        guard watchedID != user?.id else { return }
        profileListener?.remove()
        profileListener = nil
        watchedID = user?.id
        guard let id = watchedID else { return }
        profileListener = users.document(id).addSnapshotListener { [weak self] snapshot, _ in
            guard let self, let snapshot, snapshot.exists,
                  !snapshot.metadata.isFromCache, !snapshot.metadata.hasPendingWrites,
                  let latest = try? snapshot.data(as: User.self),
                  let user = self.user, user.id == id, latest != user else { return }
            self.state = .signedIn(latest)
        }
    }

    /// Writes the profile to `users/{uid}`.
    private func save(_ user: User) async throws {
        var data = try Firestore.Encoder().encode(user)
        // Merge, so fields other screens keep on this document (publicStats) survive.
        // A removed photo must still be deleted, since nil values aren't encoded.
        if user.PFP == nil { data["PFP"] = FieldValue.delete() }
        let document = users.document(user.id)
        // Firestore keeps retrying while it can't reach the server; stop waiting after 10 s.
        try await withTimeout(seconds: 10) {
            try await document.setData(data, merge: true)
        }
    }

    /// Reads users/{uid}. If the document is missing (e.g. it was deleted in the console),
    /// a basic Player profile is created so the app still works.
    private func loadProfile(for firebaseUser: FirebaseAuth.User) async throws -> User {
        let document = try await withTimeout(seconds: 10) { [users] in
            try await users.document(firebaseUser.uid).getDocument()
        }
        if document.exists {
            var user = try document.data(as: User.self)
            // The email was changed through the verification link: keep Firestore in step.
            if let authEmail = firebaseUser.email, authEmail != user.email {
                user.email = authEmail
                try? await save(user)
            }
            isEmailVerified = firebaseUser.isEmailVerified
            return user
        }
        let email = firebaseUser.email ?? ""
        let user = User(id: firebaseUser.uid,
                        name: firebaseUser.displayName ?? email.components(separatedBy: "@").first ?? "Player",
                        email: email,
                        userRole: .Player,
                        status: .approved)
        try await save(user)
        return user
    }

    /// Runs after every log in and log out, and loads the profile.
    private func handleAuthChange(_ firebaseUser: FirebaseAuth.User?) async {
        guard let firebaseUser else {
            state = .signedOut
            return
        }
        // signUp / logIn load the profile themselves.
        if isAuthenticating || user?.id == firebaseUser.uid { return }
        do {
            state = .signedIn(try await loadProfile(for: firebaseUser))
        } catch {
            // The profile could not be read (e.g. offline): ask the user to log in again.
            logOut()
        }
    }
}

// MARK: - Timeout

struct DatabaseTimeoutError: LocalizedError {
    var errorDescription: String? {
        "Couldn't reach the PolyQuiz database. Check your connection and try again."
    }
}

/// Runs `operation`, but throws `DatabaseTimeoutError` if it takes longer than `seconds`.
/// Firestore calls can't be cancelled, so this doesn't wait for them: whichever finishes
/// first (the operation or the timer) decides the result, and the other is ignored.
func withTimeout<T>(seconds: Double, _ operation: @escaping () async throws -> T) async throws -> T {
    let finished = FinishFlag()
    return try await withCheckedThrowingContinuation { continuation in
        Task {
            do {
                let value = try await operation()
                if finished.claim() { continuation.resume(returning: value) }
            } catch {
                if finished.claim() { continuation.resume(throwing: error) }
            }
        }
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            if finished.claim() { continuation.resume(throwing: DatabaseTimeoutError()) }
        }
    }
}

/// Makes sure only the first finisher resumes the continuation.
private final class FinishFlag {
    private var isFinished = false

    func claim() -> Bool {
        if isFinished { return false }
        isFinished = true
        return true
    }
}

// MARK: - Friendly error messages

/// What went wrong, in words the user understands, and which field it belongs to.
struct AuthProblem {
    /// The text field an error belongs to.
    enum Field { case email, password, none }

    let field: Field
    let message: String

    init(_ error: Error) {
        let code = AuthErrorCode(rawValue: (error as NSError).code)
        switch code {
        case .wrongPassword, .invalidCredential, .userNotFound:
            field = .password; message = "Incorrect email or password"
        case .emailAlreadyInUse:
            field = .email; message = "An account with this email already exists"
        case .invalidEmail:
            field = .email; message = "Enter a valid email address"
        case .weakPassword:
            field = .password; message = "Choose a stronger password"
        case .networkError:
            field = .none; message = "No internet connection. Try again."
        case .tooManyRequests:
            field = .none; message = "Too many attempts. Wait a moment and try again."
        default:
            field = .none; message = error.localizedDescription
        }
    }

    var isWrongCredentials: Bool { message == "Incorrect email or password" }
}
