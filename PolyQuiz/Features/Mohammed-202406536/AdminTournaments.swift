//
//  AdminTournaments.swift
//  PolyQuiz
//
//  Review Dashboard -> Tournament requests. A tournament made by a Challenge Host waits here until
//  an admin approves it. Players only see approved tournaments.
//

import SwiftUI
import FirebaseFirestore

/// The tournaments that wait for an admin, live from Firestore.
@Observable
final class AdminTournamentsModel {
    private(set) var tournaments: [Tournament] = []
    private(set) var isLoading = false
    private(set) var savingID: String?
    var banner: GameBanner?

    @ObservationIgnored private var listener: ListenerRegistration?

    var waiting: [Tournament] { tournaments.filter { $0.approval == .pending } }
    /// Rejected ones, and approved ones that are not over yet.
    var answered: [Tournament] { tournaments.filter { $0.approval != .pending && $0.status != .finished } }

    func start() {
        guard GameFirebase.isAvailable, listener == nil else { return }
        isLoading = tournaments.isEmpty
        listener = GameFirebase.shared.listenToTournaments { [weak self] list in
            self?.isLoading = false
            self?.tournaments = list.sorted { $0.date < $1.date }
        }
    }

    func stop() {
        listener?.remove()
        listener = nil
    }

    /// Approves or rejects the tournament and tells the host.
    func decide(_ tournament: Tournament, approve: Bool, reason: String = "") async {
        savingID = tournament.id
        defer { savingID = nil }
        do {
            try await GameFirebase.shared.setApproval(tournamentID: tournament.id,
                                                      approve ? .approved : .rejected, reason: reason)
        } catch {
            banner = GameBanner(title: "Could not save", message: error.localizedDescription, style: .error)
            return
        }
        banner = GameBanner(title: approve ? "\(tournament.name) approved" : "\(tournament.name) rejected",
                            message: approve ? "Players can see and join it now." : "The host can edit it and send it again.")
        try? await CreatorQuizStore.notify(
            tournament.hostID, kind: .tournament,
            title: approve ? "Tournament approved" : "Tournament not approved",
            message: approve ? "\(tournament.name) is open. Share the code \(tournament.code)."
                             : "\(tournament.name): \(reason)")
    }
}

/// Admin list of tournaments to approve.
struct AdminTournamentsView: View {
    @State private var model = AdminTournamentsModel()
    @State private var rejecting: Tournament?
    @State private var reason = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if model.isLoading {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
                } else if model.waiting.isEmpty {
                    Text("No tournaments are waiting")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                }

                ForEach(model.waiting) { card($0) }

                if !model.answered.isEmpty {
                    Text("Answered").font(.headline).foregroundStyle(Theme.ink)
                    ForEach(model.answered) { card($0) }
                }
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar("Tournament Requests")
        .gameBanner($model.banner)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
        .alert("Reject this tournament?",
               isPresented: Binding(get: { rejecting != nil }, set: { if !$0 { rejecting = nil } }),
               presenting: rejecting) { tournament in
            TextField("Reason for the host", text: $reason)
            Button("Reject", role: .destructive) {
                let text = reason.trimmingCharacters(in: .whitespacesAndNewlines)
                Task {
                    await model.decide(tournament, approve: false, reason: text.isEmpty ? "No reason was given." : text)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { tournament in
            Text("\(tournament.hostName) is told why, and can edit it and send it again.")
        }
    }

    /// One tournament with Approve and Reject.
    private func card(_ tournament: Tournament) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(tournament.name).font(.subheadline.bold())
                Spacer()
                if tournament.approval != .pending {
                    CreatorBadge(text: tournament.approval.rawValue,
                                 fill: tournament.approval == .approved ? Theme.success : Theme.danger,
                                 textColor: .white)
                }
            }
            Text("By \(tournament.hostName) · \(tournament.date.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(tournament.rounds.count == 1 ? "1 round" : "\(tournament.rounds.count) rounds") · up to \(tournament.maxPlayers) players · Prize: \(tournament.prize)")
                .font(.caption)
                .foregroundStyle(.secondary)

            if tournament.approval == .pending {
                HStack(spacing: 8) {
                    AdminPill(title: "Approve", fill: Theme.success, textColor: .white) {
                        Task { await model.decide(tournament, approve: true) }
                    }
                    AdminPill(title: "Reject", textColor: Theme.danger) {
                        reason = ""
                        rejecting = tournament
                    }
                }
                .disabled(model.savingID != nil)
                .opacity(model.savingID == tournament.id ? 0.5 : 1)
                .padding(.top, 4)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pqCard()
    }
}

#Preview {
    NavigationStack {
        AdminTournamentsView()
    }
}
