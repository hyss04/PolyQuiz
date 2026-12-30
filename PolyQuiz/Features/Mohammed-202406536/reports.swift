//
//  reports.swift
//  PolyQuiz
//

import SwiftUI

struct ReportsView: View {
    enum Filter: Hashable, CaseIterable { case open, resolved }

    @State private var filter: Filter = .open
    @State private var model = ReportListModel(.question)
    @State private var removing: ReportGroup?
    @State private var isSaving = false
    @State private var banner: GameBanner?

    private var shown: [ReportGroup] { filter == .open ? model.open : model.resolved }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                GameSegmented(options: Filter.allCases, selection: $filter) { option in
                    option == .open ? "Open (\(model.open.count))" : "Resolved"
                }

                if let message = model.errorMessage {
                    Text(message).font(.subheadline).foregroundStyle(Theme.danger)
                } else if model.isLoading {
                    ProgressView().padding(.vertical, 40)
                } else if shown.isEmpty {
                    Text(filter == .open ? "No open reports" : "No resolved reports")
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
        .gameNavBar("Reports")
        .gameBanner($banner)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
        .alert("Remove this question?",
               isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
               presenting: removing) { group in
            Button("Remove question", role: .destructive) { remove(group) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Games will stop using it, and the quiz creator is told to fix it.")
        }
    }

    private func card(_ group: ReportGroup) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "flag")
                .foregroundStyle(Theme.danger)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                Text(group.title).font(.subheadline.bold())
                Text("Reported \(group.timesText) · “\(group.mainReason)”")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if filter == .open {
                    HStack(spacing: 8) {
                        AdminPill(title: "Dismiss") { dismissReport(group) }
                        AdminPill(title: "Remove question", textColor: Theme.danger) { removing = group }
                    }
                    .disabled(isSaving)
                    .padding(.top, 4)
                } else {
                    CreatorBadge(text: group.resolution)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Theme.ink)
        .padding(12)
        .pqCard()
    }

    private func dismissReport(_ group: ReportGroup) {
        save {
            try await ReportStore.resolve(group, resolution: "Dismissed")
            banner = GameBanner(title: "Report dismissed")
        }
    }

    private func remove(_ group: ReportGroup) {
        save {
            guard try await ReportStore.removeQuestion(group.targetID) > 0 else {
                banner = GameBanner(title: "Question not found in an approved quiz",
                                    message: "It may be built into the app, or its quiz was unpublished.",
                                    style: .warning)
                return
            }
            try await ReportStore.resolve(group, resolution: "Question removed")
            banner = GameBanner(title: "Question removed", message: "Games will not use it any more.")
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

#Preview {
    NavigationStack {
        ReportsView()
    }
}
