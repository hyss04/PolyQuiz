//
//  AdminAccounts.swift
//  PolyQuiz
//
//  Accounts screen for admins: approve new accounts, edit a profile, change roles, ban and unban.
//  Reported players are in Reports, which opens the same account page.
//
//  A banned account has status "pending" and isSuspended = true on users/{uid}. ContentView shows it
//  AccountBannedView instead of the app, and the Firestore rules stop it from changing its own document.
//  A removed account is the same, plus isRemoved = true, which hides it here. An app can't delete another
//  person's login: that is done in the Firebase console (Authentication > Users).
//

import SwiftUI
import FirebaseFirestore

/// All accounts, live from Firestore, and what an admin can do with them.
@Observable
final class AdminAccountsModel {
    private(set) var users: [User] = []
    /// Banned user id → the status to give back later.
    private(set) var banned: [String: String] = [:]
    private(set) var isLoading = false
    private(set) var savingID: String?
    var errorMessage: String?
    var banner: GameBanner?

    @ObservationIgnored private var listener: ListenerRegistration?
    /// The screens using this list now. It disconnects when the last one closes.
    @ObservationIgnored private var viewers: Set<String> = []

    var waiting: [User] {
        users.filter { $0.status == .pending && banned[$0.id] == nil }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Users who asked for a bigger role in Settings and keep playing while they wait.
    var roleRequests: [User] { Self.roleRequests(in: users.filter { banned[$0.id] == nil }) }

    /// Guests never chose a name. They get the one other players see in rooms, like "Player 0E7V".
    /// Only for this list: the name is not saved.
    static func named(_ user: User) -> User {
        guard user.name.isEmpty else { return user }
        var guest = user
        guest.name = "Player \(user.id.prefix(4))"
        return guest
    }

    var bannedUsers: [User] { users.filter { banned[$0.id] != nil } }

    func users(matching search: String) -> [User] { Self.users(users, matching: search) }

    static func users(_ users: [User], matching search: String) -> [User] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return users }
        return users.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.email.localizedCaseInsensitiveContains(query)
        }
    }

    static func roleRequests(in users: [User]) -> [User] {
        users.filter { user in
            guard let role = user.requestedRole else { return false }
            return user.status == .approved && role > user.userRole
        }
    }

    var requestCount: Int { waiting.count + roleRequests.count }

    /// Starts listening. Two screens share this model, so it counts who is watching.
    func start(viewer: String) {
        viewers.insert(viewer)
        guard GameFirebase.isAvailable, listener == nil else { return }
        isLoading = users.isEmpty
        errorMessage = nil
        listener = Firestore.firestore().collection("users").addSnapshotListener { [weak self] snapshot, error in
            guard let self else { return }
            self.isLoading = false
            if let snapshot {
                var banned: [String: String] = [:]
                for document in snapshot.documents where document.get("isSuspended") as? Bool == true {
                    banned[document.documentID] = document.get("statusBeforeSuspension") as? String ?? "approved"
                }
                self.banned = banned
                self.users = snapshot.documents
                    .filter { $0.get("isRemoved") as? Bool != true }
                    .compactMap { try? $0.data(as: User.self) }
                    .map { Self.named($0) }
                    .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            } else if let error {
                self.errorMessage = error.localizedDescription
                self.disconnect()
            }
        }
    }

    func stop(viewer: String) {
        viewers.remove(viewer)
        if viewers.isEmpty { disconnect() }
    }

    private func disconnect() {
        listener?.remove()
        listener = nil
    }

    /// Blocks the account and remembers its status. Returns false if it could not be saved.
    func ban(_ user: User) async -> Bool {
        savingID = user.id
        defer { savingID = nil }
        do {
            var changed = user
            changed.status = .pending
            // encoded, so the text is exactly what the User type saves
            let before = try Firestore.Encoder().encode(user)["status"] as? String ?? "approved"
            let pending = try Firestore.Encoder().encode(changed)["status"] as? String ?? "pending"
            let fields: [String: Any] = ["status": pending, "isSuspended": true, "statusBeforeSuspension": before]
            let document = Firestore.firestore().collection("users").document(user.id)
            try await withTimeout(seconds: 10) { try await document.updateData(fields) }
            banner = GameBanner(title: "\(user.name) was banned",
                                message: "They can't use PolyQuiz until an admin unbans them.")
            return true
        } catch {
            banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            return false
        }
    }

    /// Gives the account its old status back.
    func unban(_ user: User) async {
        savingID = user.id
        defer { savingID = nil }
        do {
            let fields: [String: Any] = ["status": banned[user.id] ?? "approved",
                                         "isSuspended": false,
                                         "statusBeforeSuspension": FieldValue.delete()]
            let document = Firestore.firestore().collection("users").document(user.id)
            try await withTimeout(seconds: 10) { try await document.updateData(fields) }
            banner = GameBanner(title: "\(user.name) was unbanned", message: "They can use PolyQuiz again.")
        } catch {
            banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
        }
    }

    /// Sets the new role, which also answers a waiting request, and tells the user.
    func changeRole(of user: User, to role: UserRole) async {
        savingID = user.id
        defer { savingID = nil }
        do {
            var changed = user
            changed.userRole = role
            let encoded = try Firestore.Encoder().encode(changed)
            var fields = encoded.filter { $0.key == "userRole" }
            fields["requestedRole"] = FieldValue.delete()       // a waiting request is answered by this
            let changes = fields
            let document = Firestore.firestore().collection("users").document(user.id)
            try await withTimeout(seconds: 10) { try await document.updateData(changes) }
        } catch {
            banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            return
        }
        banner = GameBanner(title: "\(user.name) is now \(role == .Admin ? "an" : "a") \(role.title)",
                            message: "Their app changes by itself.")
        try? await CreatorQuizStore.notify(user.id, kind: .general, title: "Your role changed",
                                           message: "You are now \(role == .Admin ? "an" : "a") \(role.title).")
    }

    /// Answers a role request from Settings. Approve gives the role, Reject only removes the request.
    func decideRole(_ user: User, approve: Bool) async {
        guard let role = user.requestedRole else { return }
        if approve {
            await changeRole(of: user, to: role)
            return
        }
        savingID = user.id
        defer { savingID = nil }
        do {
            let document = Firestore.firestore().collection("users").document(user.id)
            try await withTimeout(seconds: 10) {
                try await document.updateData(["requestedRole": FieldValue.delete()])
            }
        } catch {
            banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            return
        }
        banner = GameBanner(title: "\(user.name)'s request was not approved")
        try? await CreatorQuizStore.notify(user.id, kind: .general, title: "Request not approved",
                                           message: "Your \(role.title) request was not approved. You can ask again in Settings.")
    }

    /// What is wrong with a name an admin typed. nil when it can be saved.
    static func nameError(_ name: String) -> String? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { return "Enter a name" }
        return name.count > 30 ? "Use 30 characters or fewer" : nil
    }

    /// Changes the name and can take the photo away, also on the player's quizzes. The player is told.
    func editProfile(of user: User, name: String, removePhoto: Bool) async -> Bool {
        savingID = user.id
        defer { savingID = nil }
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let database = Firestore.firestore()
        do {
            var changes: [String: Any] = ["name": name]
            if removePhoto { changes["PFP"] = FieldValue.delete() }
            let fields = changes, document = database.collection("users").document(user.id)
            try await withTimeout(seconds: 10) { try await document.updateData(fields) }
        } catch {
            banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            return false
        }
        // quizzes keep a copy of the creator's name
        if name != user.name,
           let quizzes = try? await database.collection("quizzes").whereField("creatorID", isEqualTo: user.id).getDocuments() {
            for quiz in quizzes.documents { try? await quiz.reference.updateData(["creatorName": name]) }
        }
        banner = GameBanner(title: "Profile saved", message: "\(name)'s app changes by itself.")
        let what = [name != user.name ? "Your name is now \(name)." : nil,
                    removePhoto ? "Your photo was removed." : nil].compactMap(\.self).joined(separator: " ")
        try? await CreatorQuizStore.notify(user.id, kind: .general, title: "An admin edited your profile", message: what)
        return true
    }

    /// Locks the account for good and hides it from this list.
    func remove(_ user: User) async -> Bool {
        savingID = user.id
        defer { savingID = nil }
        do {
            var changed = user
            changed.status = .pending
            let pending = try Firestore.Encoder().encode(changed)["status"] as? String ?? "pending"
            let fields: [String: Any] = ["status": pending, "isSuspended": true, "isRemoved": true]
            let document = Firestore.firestore().collection("users").document(user.id)
            try await withTimeout(seconds: 10) { try await document.updateData(fields) }
            banner = GameBanner(title: "\(user.name) was removed")
            return true
        } catch {
            banner = GameBanner(title: "Could not remove", message: error.localizedDescription, style: .error)
            return false
        }
    }

    /// Approve keeps the role they asked for. Reject turns the account into a normal Player.
    func decide(_ user: User, approve: Bool) async {
        savingID = user.id
        defer { savingID = nil }

        var changed = user
        changed.status = .approved
        if !approve { changed.userRole = .Player }

        do {
            // only these two fields, so nothing else on the profile is overwritten
            let encoded = try Firestore.Encoder().encode(changed)
            let fields = encoded.filter { $0.key == "status" || $0.key == "userRole" }
            let document = Firestore.firestore().collection("users").document(user.id)
            try await withTimeout(seconds: 10) { try await document.updateData(fields) }
        } catch {
            banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            return
        }

        banner = GameBanner(title: approve ? "\(user.name) was approved" : "\(user.name) was not approved",
                            message: approve ? "Their app opens by itself."
                                             : "They can still use the app as a Player.")
        try? await CreatorQuizStore.notify(
            user.id, kind: .general,
            title: approve ? "Account approved" : "Request not approved",
            message: approve ? "You can now use PolyQuiz as a \(user.userRole.title)."
                             : "Your \(user.userRole.title) request was not approved. You can still play.")
    }
}

/// Admin list of accounts: role requests, all users and banned users.
struct AdminAccountsView: View {
    /// The three tabs of the screen.
    enum Part: Hashable, CaseIterable { case approvals, users, banned }

    @State private var part: Part = .approvals
    @State private var search = ""
    @State private var model = AdminAccountsModel()
    @State private var openedID: String?         // the account page that is open

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                GameSegmented(options: Part.allCases, selection: $part) { item in
                    switch item {
                    case .approvals: "Requests (\(model.requestCount))"
                    case .users:     "Users"
                    case .banned:    "Banned (\(model.bannedUsers.count))"
                    }
                }

                if let message = model.errorMessage {
                    Text(message).font(.subheadline).foregroundStyle(Theme.danger)
                } else if model.isLoading {
                    ProgressView().padding(.vertical, 40)
                } else if part == .approvals {
                    if model.requestCount == 0 {
                        emptyText("No requests are waiting")
                    }
                    ForEach(model.waiting, id: \.id) { approvalCard($0) }
                    ForEach(model.roleRequests, id: \.id) { roleCard($0) }
                } else if part == .users {
                    searchField
                    let shown = model.users(matching: search)
                    if shown.isEmpty { emptyText("No accounts match your search") }
                    ForEach(shown, id: \.id) { userCard($0) }
                } else {
                    if model.bannedUsers.isEmpty { emptyText("No banned accounts") }
                    ForEach(model.bannedUsers, id: \.id) { bannedCard($0) }
                }
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar("Accounts")
        .gameBanner($model.banner)
        .onAppear { model.start(viewer: "list") }
        .onDisappear { model.stop(viewer: "list") }
        .navigationDestination(item: $openedID) { AdminAccountDetailView(model: model, userID: $0) }
    }

    // MARK: Accounts

    private func approvalCard(_ user: User) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(user.name).font(.subheadline.bold())
                Spacer()
                Text("Requested \(user.createdAt.formatted(.relative(presentation: .numeric, unitsStyle: .narrow)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            CreatorBadge(text: user.userRole.title, fill: Theme.highlight)
            HStack(spacing: 8) {
                AdminPill(title: "Approve", fill: Theme.success, textColor: .white) {
                    Task { await model.decide(user, approve: true) }
                }
                AdminPill(title: "Reject") {
                    Task { await model.decide(user, approve: false) }
                }
                AdminPill(title: "Info") { openedID = user.id }
            }
            .disabled(model.savingID != nil)
            .opacity(model.savingID == user.id ? 0.5 : 1)
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pqCard()
    }

    /// "Player → Quiz Creator", asked for in Settings.
    private func roleCard(_ user: User) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(user.name).font(.subheadline.bold())
            HStack(spacing: 6) {
                CreatorBadge(text: user.userRole.title)
                Image(systemName: "arrow.right").font(.caption).accessibilityLabel("wants to be a")
                CreatorBadge(text: user.requestedRole?.title ?? "", fill: Theme.highlight)
            }
            HStack(spacing: 8) {
                AdminPill(title: "Approve", fill: Theme.success, textColor: .white) {
                    Task { await model.decideRole(user, approve: true) }
                }
                AdminPill(title: "Reject") { Task { await model.decideRole(user, approve: false) } }
                AdminPill(title: "Info") { openedID = user.id }
            }
            .disabled(model.savingID != nil)
            .opacity(model.savingID == user.id ? 0.5 : 1)
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pqCard()
    }

    private func emptyText(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .padding(.vertical, 40)
    }

    /// Search for the Users tab.
    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField("Search by name or email", text: $search)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .padding(12)
        .pqCard(shadow: false)
    }

    /// A banned account with Unban right on the card.
    private func bannedCard(_ user: User) -> some View {
        HStack(spacing: 12) {
            GameAvatar(name: user.name)
            VStack(alignment: .leading, spacing: 2) {
                Text(user.name).font(.subheadline.bold())
                Text(user.userRole.title).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            AdminPill(title: "Info") { openedID = user.id }
            AdminPill(title: "Unban", fill: Theme.success, textColor: .white) {
                Task { await model.unban(user) }
            }
        }
        .disabled(model.savingID != nil)
        .opacity(model.savingID == user.id ? 0.5 : 1)
        .foregroundStyle(Theme.ink)
        .padding(12)
        .pqCard()
    }

    /// One user in the list; opens the account.
    private func userCard(_ user: User) -> some View {
        Button { openedID = user.id } label: {
            HStack(spacing: 12) {
                GameAvatar(name: user.name)
                VStack(alignment: .leading, spacing: 2) {
                    Text(user.name).font(.subheadline.bold())
                    Text(user.userRole.title).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if model.banned[user.id] != nil {
                    CreatorBadge(text: "Banned", fill: Theme.danger, textColor: .white)
                } else if user.status == .pending {
                    CreatorBadge(text: "Pending", fill: Theme.warning, textColor: .black)
                }
                Image(systemName: "chevron.right").font(.caption.bold())
            }
            .foregroundStyle(Theme.ink)
            .padding(12)
            .pqCard(shadow: false)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the account")
    }
}

// MARK: - One account

struct AdminAccountDetailView: View {
    @Bindable var model: AdminAccountsModel
    let userID: String
    /// Told what was done ("Banned"), so Reports can close the report.
    var onHandled: (String) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session: SessionStore?     // nil in previews
    @State private var newRole: UserRole?
    @State private var confirmBan = false
    @State private var confirmRemove = false
    @State private var editing: User?

    private let roles: [UserRole] = [.Player, .QuizCreator, .ChallengeHost, .Admin]

    private var user: User? { model.users.first { $0.id == userID } }
    private var isMe: Bool { session?.user?.id == userID }
    private var isBanned: Bool { model.banned[userID] != nil }

    var body: some View {
        ScrollView {
            if let user {
                VStack(alignment: .leading, spacing: 16) {
                    header(user)
                    info(user)
                    NavigationLink("User's quizzes") {
                        AdminUserQuizzesView(userID: user.id, userName: user.name)
                    }
                    .buttonStyle(.gamePrimary)
                    if isMe {
                        Text("This is your own account. Another admin has to change it.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Button("Edit profile") { editing = user }
                            .buttonStyle(.gameSecondary)
                        roleMenu(user)
                        buttons(user)
                    }
                }
                .foregroundStyle(Theme.ink)
                .disabled(model.savingID != nil)
                .padding()
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            } else {
                Text("This account is not available.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            }
        }
        .gameNavBar("Account")
        .gameBanner($model.banner)
        .onAppear { model.start(viewer: "detail") }
        .onDisappear { model.stop(viewer: "detail") }
        .sheet(item: $editing) { user in
            AdminEditProfileView(model: model, user: user) { onHandled("Profile edited") }
                .presentationDetents([.medium, .large])
                .presentationBackground(Theme.sheet)
        }
        .alert("Change role?",
               isPresented: Binding(get: { newRole != nil }, set: { if !$0 { newRole = nil } }),
               presenting: newRole) { role in
            Button("Change") {
                guard let user else { return }
                Task { await model.changeRole(of: user, to: role) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { role in
            Text(role == .Admin
                 ? "\(user?.name ?? "") will become an Admin and can manage every quiz and account."
                 : "\(user?.name ?? "") will become a \(role.title).")
        }
        .alert("Ban this account?", isPresented: $confirmBan) {
            Button("Ban", role: .destructive) {
                guard let user else { return }
                Task { if await model.ban(user) { onHandled("Banned") } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("\(user?.name ?? "This user") can't use PolyQuiz until an admin unbans the account. Their games and profile are kept.")
        }
        .alert("Remove this account?", isPresented: $confirmRemove) {
            Button("Remove", role: .destructive) {
                guard let user else { return }
                Task {
                    guard await model.remove(user) else { return }
                    onHandled("Account removed")
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They will be locked out and hidden from this list. This can't be undone in the app.")
        }
    }

    /// Photo, name and status.
    private func header(_ user: User) -> some View {
        VStack(spacing: 8) {
            if let photo = user.PFP, !photo.isEmpty {
                ProfileAvatar(initial: user.initial, photoURL: photo, size: 80)
            } else {
                GameAvatar(name: user.name, size: 80)
            }
            Text(user.name).font(.title3.bold())
            if isBanned {
                CreatorBadge(text: "Banned", fill: Theme.danger, textColor: .white)
            } else if user.status == .pending {
                CreatorBadge(text: "Waiting for approval", fill: Theme.warning, textColor: .black)
            } else {
                CreatorBadge(text: "Active", fill: Theme.success, textColor: .white)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Email, role, joined date and favourites.
    private func info(_ user: User) -> some View {
        VStack(spacing: 12) {
            // on its own line, because emails are too long to fit next to the label
            VStack(alignment: .leading, spacing: 4) {
                Text("Email").font(.caption).foregroundStyle(.secondary)
                Text(user.email.isEmpty ? "Guest, no email" : user.email)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            Divider()
            infoRow("Role", user.userRole.title)
            Divider()
            infoRow("Joined", user.createdAt.formatted(date: .abbreviated, time: .omitted))
            Divider()
            infoRow("Favourites", user.currentFavourites.isEmpty
                    ? "None" : user.currentFavourites.joined(separator: ", "))
        }
        .padding(14)
        .pqCard(shadow: false)
    }

    /// One label with its value.
    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Menu that changes the role.
    private func roleMenu(_ user: User) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Change role").font(.caption).foregroundStyle(.secondary)
            Menu {
                ForEach(roles.filter { $0 != user.userRole }, id: \.self) { role in
                    Button(role.title) { newRole = role }
                }
            } label: {
                HStack {
                    Text(user.userRole.title)
                    Spacer()
                    Image(systemName: "chevron.down")
                }
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
                .padding(12)
                .pqCard(shadow: false)
            }
            .accessibilityLabel("Change role, now \(user.userRole.title)")
        }
    }

    /// Ban or Unban, and Remove.
    @ViewBuilder
    private func buttons(_ user: User) -> some View {
        VStack(spacing: 12) {
            if isBanned {
                Button("Unban account") { Task { await model.unban(user) } }
                    .buttonStyle(.gamePrimary)
            } else {
                if user.status == .pending {
                    Button("Approve") { Task { await model.decide(user, approve: true) } }
                        .buttonStyle(.gamePrimary)
                }
                Button { confirmBan = true } label: {
                    Label("Ban account", systemImage: "nosign").foregroundStyle(Theme.danger)
                }
                .buttonStyle(.gameSecondary)
            }
            Button("Remove account") { confirmRemove = true }
                .buttonStyle(.gameDestructive)
        }
        .padding(.top, 4)
    }
}

// MARK: - Edit a profile

/// Sheet where an admin changes a player's name or takes their photo away.
private struct AdminEditProfileView: View {
    let model: AdminAccountsModel
    let user: User
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var removePhoto = false
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(model: AdminAccountsModel, user: User, onSaved: @escaping () -> Void) {
        self.model = model
        self.user = user
        self.onSaved = onSaved
        _name = State(initialValue: user.name)
    }

    private var photo: String? { user.PFP.flatMap { $0.isEmpty ? nil : $0 } }
    private var hasChanges: Bool {
        removePhoto || name.trimmingCharacters(in: .whitespacesAndNewlines) != user.name
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Edit profile").font(.headline).padding(.top, 24)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Name").font(.caption).foregroundStyle(.secondary)
                    TextField("Name", text: $name)
                        .autocorrectionDisabled()
                        .padding(12)
                        .pqCard(shadow: false)
                        .onChange(of: name) { errorMessage = nil }
                }

                if let photo {
                    HStack(spacing: 12) {
                        ProfileAvatar(initial: user.initial, photoURL: removePhoto ? nil : photo, size: 56)
                        Toggle("Remove photo", isOn: $removePhoto).tint(Theme.action)
                    }
                }

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(Theme.danger)
                }

                Text("The player gets a notification about the change.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button(isSaving ? "Saving..." : "Save", action: save)
                    .buttonStyle(.gamePrimary)
                    .disabled(!hasChanges || isSaving)
                Button("Cancel") { dismiss() }
                    .buttonStyle(.gameSecondary)
            }
            .foregroundStyle(Theme.ink)
            .padding()
        }
        .presentationDragIndicator(.visible)
    }

    private func save() {
        errorMessage = AdminAccountsModel.nameError(name)
        guard errorMessage == nil else { return }
        isSaving = true
        Task {
            if await model.editProfile(of: user, name: name, removePhoto: removePhoto) {
                onSaved()
                dismiss()
            } else {
                errorMessage = model.banner?.message ?? "Could not save"
            }
            isSaving = false
        }
    }
}

// MARK: - Quizzes made by one user

struct AdminUserQuizzesView: View {
    /// The filter chips above the user's quizzes.
    enum Filter: Hashable, CaseIterable { case all, pending, approved, rejected }

    let userID: String
    let userName: String

    @State private var filter: Filter = .all
    @State private var model = CreatorQuizList()
    @State private var deleting: SubmittedQuiz?
    @State private var isSaving = false
    @State private var banner: GameBanner?

    private var quizzes: [SubmittedQuiz] { model.quizzes.filter { $0.creatorID == userID } }

    /// The quizzes for the chosen filter.
    private var shown: [SubmittedQuiz] {
        switch filter {
        case .all:      quizzes
        case .pending:  quizzes.filter { $0.status == .pending }
        case .approved: quizzes.filter { $0.status == .approved }
        case .rejected: quizzes.filter { $0.status == .rejected }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text("\(userName) · \(quizzes.count == 1 ? "1 quiz" : "\(quizzes.count) quizzes")")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)

                GameSegmented(options: Filter.allCases, selection: $filter) { filterTitle($0) }

                if let message = model.errorMessage {
                    Text(message).font(.subheadline).foregroundStyle(Theme.danger)
                } else if model.isLoading {
                    ProgressView().padding(.vertical, 40)
                } else if shown.isEmpty {
                    Text("No quizzes here")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 40)
                }

                ForEach(shown) { card($0) }
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar("User's Quizzes")
        .gameBanner($banner)
        .onAppear { model.start(.everyone, viewer: "userQuizzes") }
        .onDisappear { model.stop(viewer: "userQuizzes") }
        .alert("Delete this quiz?",
               isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
               presenting: deleting) { quiz in
            Button("Delete", role: .destructive) { delete(quiz) }
            Button("Cancel", role: .cancel) {}
        } message: { quiz in
            Text("\(quiz.title) will be deleted for good. This can't be undone.")
        }
    }

    private func filterTitle(_ filter: Filter) -> String {
        switch filter {
        case .all:      "All"
        case .pending:  "Pending"
        case .approved: "Approved"
        case .rejected: "Rejected"
        }
    }

    /// One of the user's quizzes, with its status.
    private func card(_ quiz: SubmittedQuiz) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(quiz.title).font(.subheadline.bold())
                Spacer()
                CreatorStatusBadge(status: quiz.status)
            }
            Text("\(quiz.category) · \(quiz.difficulty) · \(quiz.questions.count) questions")
                .font(.caption)
                .foregroundStyle(.secondary)
            if quiz.status == .rejected && !quiz.rejectionReason.isEmpty {
                Text("Reason: \(quiz.rejectionReason)")
                    .font(.caption)
                    .foregroundStyle(Theme.danger)
            }

            HStack(spacing: 8) {
                // an unpublished quiz was taken down by its creator, so there is nothing to review
                if quiz.status != .draft {
                    NavigationLink {
                        QuizReviewView(quiz: quiz)       // approve, reject, flag and edit
                    } label: {
                        Text(quiz.status == .pending ? "Review" : "Manage")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 7)
                            .background(Theme.action, in: .capsule)
                            .overlay(Capsule().stroke(Theme.outline, lineWidth: Theme.border))
                    }
                    .buttonStyle(.plain)
                }
                if quiz.status == .approved {
                    AdminPill(title: "Unpublish") { unpublish(quiz) }
                }
                AdminPill(title: "Delete", textColor: Theme.danger) { deleting = quiz }
            }
            .disabled(isSaving)
            .padding(.top, 2)
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pqCard()
    }

    private func unpublish(_ quiz: SubmittedQuiz) {
        save {
            try await CreatorQuizStore.unpublish(quiz.id)
            banner = GameBanner(title: "\(quiz.title) was unpublished")
            try? await CreatorQuizStore.notify(
                userID, kind: .general, title: "Quiz unpublished",
                message: "An admin unpublished \(quiz.title). Submit it again to publish it.")
        }
    }

    private func delete(_ quiz: SubmittedQuiz) {
        save {
            try await CreatorQuizStore.delete(quiz.id)
            banner = GameBanner(title: "\(quiz.title) was deleted")
            try? await CreatorQuizStore.notify(userID, kind: .general, title: "Quiz deleted",
                                               message: "An admin deleted \(quiz.title).")
        }
    }

    /// Runs the work and shows a banner if it fails.
    private func save(_ work: @escaping () async throws -> Void) {
        isSaving = true
        Task {
            do {
                try await work()
            } catch {
                banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            }
            isSaving = false
        }
    }
}

#Preview("Accounts") {
    NavigationStack { AdminAccountsView() }
}
