//
//  AdminAccounts.swift
//  PolyQuiz
//
//  Accounts screen for admins: approve new accounts and handle reported players.
//
//  A suspended account has status "pending" and isSuspended = true on users/{uid}. The app already
//  stops pending accounts at the waiting screen, and the Firestore rules stop them from leaving it.
//  A removed account is the same, plus isRemoved = true, which hides it here. An app can't delete anothers
//  person's login: that is done in the Firebase console (Authentication > Users).
//

import SwiftUI
import FirebaseFirestore

@Observable
final class AdminAccountsModel {
    private(set) var users: [User] = []
    /// Suspended user id → the status to give back later.
    private(set) var suspended: [String: String] = [:]
    private(set) var isLoading = false
    private(set) var savingID: String?
    var errorMessage: String?
    var banner: GameBanner?

    @ObservationIgnored private var listener: ListenerRegistration?
    /// The screens using this list now. It disconnects when the last one closes.
    @ObservationIgnored private var viewers: Set<String> = []

    var waiting: [User] {
        users.filter { $0.status == .pending && suspended[$0.id] == nil }.sorted { $0.createdAt < $1.createdAt }
    }

    func start(viewer: String) {
        viewers.insert(viewer)
        guard GameFirebase.isAvailable, listener == nil else { return }
        isLoading = users.isEmpty
        errorMessage = nil
        listener = Firestore.firestore().collection("users").addSnapshotListener { [weak self] snapshot, error in
            guard let self else { return }
            self.isLoading = false
            if let snapshot {
                var suspended: [String: String] = [:]
                for document in snapshot.documents where document.get("isSuspended") as? Bool == true {
                    suspended[document.documentID] = document.get("statusBeforeSuspension") as? String ?? "approved"
                }
                self.suspended = suspended
                self.users = snapshot.documents
                    .filter { $0.get("isRemoved") as? Bool != true }
                    .compactMap { try? $0.data(as: User.self) }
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

    func suspend(_ user: User) async -> Bool {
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
            banner = GameBanner(title: "\(user.name) was suspended")
            return true
        } catch {
            banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            return false
        }
    }

    func unsuspend(_ user: User) async {
        savingID = user.id
        defer { savingID = nil }
        do {
            let fields: [String: Any] = ["status": suspended[user.id] ?? "approved",
                                         "isSuspended": false,
                                         "statusBeforeSuspension": FieldValue.delete()]
            let document = Firestore.firestore().collection("users").document(user.id)
            try await withTimeout(seconds: 10) { try await document.updateData(fields) }
            banner = GameBanner(title: "\(user.name) can use PolyQuiz again")
        } catch {
            banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
        }
    }

    func changeRole(of user: User, to role: UserRole) async {
        savingID = user.id
        defer { savingID = nil }
        do {
            var changed = user
            changed.userRole = role
            let encoded = try Firestore.Encoder().encode(changed)
            let fields = encoded.filter { $0.key == "userRole" }
            let document = Firestore.firestore().collection("users").document(user.id)
            try await withTimeout(seconds: 10) { try await document.updateData(fields) }
        } catch {
            banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            return
        }
        banner = GameBanner(title: "\(user.name) is now a \(role.title)",
                            message: "They need to log in again to see the change.")
        try? await CreatorQuizStore.notify(user.id, kind: .general, title: "Your role changed",
                                           message: "You are now a \(role.title). Log in again to use it.")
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
                            message: approve ? "They need to log in again to see the change."
                                             : "They can still use the app as a Player.")
        try? await CreatorQuizStore.notify(
            user.id, kind: .general,
            title: approve ? "Account approved" : "Request not approved",
            message: approve ? "You can now use PolyQuiz as a \(user.userRole.title)."
                             : "Your \(user.userRole.title) request was not approved. You can still play.")
    }
}

struct AdminAccountsView: View {
    enum Part: Hashable, CaseIterable { case approvals, users }

    @State private var part: Part = .approvals
    @State private var model = AdminAccountsModel()
    @State private var reports = ReportListModel(.user)
    @State private var suspending: ReportGroup?
    @State private var openedID: String?         // the account page that is open
    @Environment(SessionStore.self) private var session: SessionStore?     // nil in previews

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                GameSegmented(options: Part.allCases, selection: $part) { item in
                    item == .approvals ? "Approvals (\(model.waiting.count))" : "Users"
                }

                if let message = model.errorMessage {
                    Text(message).font(.subheadline).foregroundStyle(Theme.danger)
                } else if model.isLoading {
                    ProgressView().padding(.vertical, 40)
                } else if part == .approvals {
                    if model.waiting.isEmpty {
                        Text("No accounts are waiting")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 40)
                    }
                    ForEach(model.waiting, id: \.id) { approvalCard($0) }
                    reportedUsers
                } else {
                    ForEach(model.users, id: \.id) { userCard($0) }
                }
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar("Accounts")
        .gameBanner($model.banner)
        .onAppear {
            model.start(viewer: "list")
            reports.start()
        }
        .onDisappear {
            model.stop(viewer: "list")
            reports.stop()
        }
        .navigationDestination(item: $openedID) { AdminAccountDetailView(model: model, userID: $0) }
        .alert("Suspend this player?",
               isPresented: Binding(get: { suspending != nil }, set: { if !$0 { suspending = nil } }),
               presenting: suspending) { group in
            Button("Suspend", role: .destructive) { suspend(group) }
            Button("Cancel", role: .cancel) {}
        } message: { group in
            Text("\(group.title) can't use PolyQuiz until an admin ends the suspension in Users.")
        }
    }

    // MARK: Reported users

    @ViewBuilder
    private var reportedUsers: some View {
        Text("Reported users")
            .font(.headline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)

        if let message = reports.errorMessage {
            Text(message).font(.subheadline).foregroundStyle(Theme.danger)
        } else if reports.open.isEmpty {
            Text("No reported users")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        ForEach(reports.open) { reportCard($0) }
    }

    private func reportCard(_ group: ReportGroup) -> some View {
        let user = model.users.first { $0.id == group.targetID }
        // not for deleted accounts, already suspended ones, or the admin's own account
        let canSuspend = user != nil && model.suspended[group.targetID] == nil
            && group.targetID != session?.user?.id

        return VStack(alignment: .leading, spacing: 8) {
            Text(user?.name ?? group.title).font(.subheadline.bold())
            Text("\(user?.userRole.title ?? "Deleted account") · reported \(group.timesText) for \(group.mainReason.lowercased())")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                if canSuspend {
                    AdminPill(title: "Suspend", fill: Theme.danger, textColor: .white) { suspending = group }
                }
                AdminPill(title: "Dismiss") { resolve(group, "Dismissed") }
            }
            .disabled(model.savingID != nil)
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pqCard()
    }

    private func suspend(_ group: ReportGroup) {
        guard let user = model.users.first(where: { $0.id == group.targetID }) else { return }
        Task {
            if await model.suspend(user) { resolve(group, "Suspended") }
        }
    }

    private func resolve(_ group: ReportGroup, _ resolution: String) {
        Task {
            do {
                try await ReportStore.resolve(group, resolution: resolution)
            } catch {
                model.banner = GameBanner(title: "Could not close the report",
                                          message: error.localizedDescription, style: .error)
            }
        }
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

    private func userCard(_ user: User) -> some View {
        Button { openedID = user.id } label: {
            HStack(spacing: 12) {
                GameAvatar(name: user.name)
                VStack(alignment: .leading, spacing: 2) {
                    Text(user.name).font(.subheadline.bold())
                    Text(user.userRole.title).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if model.suspended[user.id] != nil {
                    CreatorBadge(text: "Suspended", fill: Theme.danger, textColor: .white)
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

    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session: SessionStore?     // nil in previews
    @State private var newRole: UserRole?
    @State private var confirmSuspend = false
    @State private var confirmRemove = false

    private let roles: [UserRole] = [.Player, .QuizCreator, .ChallengeHost, .Admin]

    private var user: User? { model.users.first { $0.id == userID } }
    private var isMe: Bool { session?.user?.id == userID }
    private var isSuspended: Bool { model.suspended[userID] != nil }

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
        .alert("Suspend this account?", isPresented: $confirmSuspend) {
            Button("Suspend", role: .destructive) {
                guard let user else { return }
                Task { _ = await model.suspend(user) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They can't use PolyQuiz until an admin ends the suspension.")
        }
        .alert("Remove this account?", isPresented: $confirmRemove) {
            Button("Remove", role: .destructive) {
                guard let user else { return }
                Task {
                    if await model.remove(user) { dismiss() }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They will be locked out and hidden from this list. This can't be undone in the app.")
        }
    }

    private func header(_ user: User) -> some View {
        VStack(spacing: 8) {
            if let photo = user.PFP, !photo.isEmpty {
                ProfileAvatar(initial: user.initial, photoURL: photo, size: 80)
            } else {
                GameAvatar(name: user.name, size: 80)
            }
            Text(user.name).font(.title3.bold())
            if isSuspended {
                CreatorBadge(text: "Suspended", fill: Theme.danger, textColor: .white)
            } else if user.status == .pending {
                CreatorBadge(text: "Waiting for approval", fill: Theme.warning, textColor: .black)
            } else {
                CreatorBadge(text: "Active", fill: Theme.success, textColor: .white)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func info(_ user: User) -> some View {
        VStack(spacing: 12) {
            // on its own line, because emails are too long to fit next to the label
            VStack(alignment: .leading, spacing: 4) {
                Text("Email").font(.caption).foregroundStyle(.secondary)
                Text(user.email)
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
            infoRow("Favourites", user.favouriteCategories.isEmpty
                    ? "None" : user.favouriteCategories.joined(separator: ", "))
        }
        .padding(14)
        .pqCard(shadow: false)
    }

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

    @ViewBuilder
    private func buttons(_ user: User) -> some View {
        VStack(spacing: 12) {
            if isSuspended {
                Button("End suspension") { Task { await model.unsuspend(user) } }
                    .buttonStyle(.gamePrimary)
            } else {
                if user.status == .pending {
                    Button("Approve") { Task { await model.decide(user, approve: true) } }
                        .buttonStyle(.gamePrimary)
                }
                Button { confirmSuspend = true } label: {
                    Text("Suspend account").foregroundStyle(Theme.danger)
                }
                .buttonStyle(.gameSecondary)
            }
            Button("Remove account") { confirmRemove = true }
                .buttonStyle(.gameDestructive)
        }
        .padding(.top, 4)
    }
}

// MARK: - Quizzes made by one user

struct AdminUserQuizzesView: View {
    enum Filter: Hashable, CaseIterable { case all, pending, approved, rejected }

    let userID: String
    let userName: String

    @State private var filter: Filter = .all
    @State private var model = CreatorQuizList()
    @State private var deleting: SubmittedQuiz?
    @State private var isSaving = false
    @State private var banner: GameBanner?

    private var quizzes: [SubmittedQuiz] { model.quizzes.filter { $0.creatorID == userID } }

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
                            .background(Theme.navy, in: .capsule)
                            .overlay(Capsule().stroke(Theme.ink, lineWidth: Theme.border))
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
