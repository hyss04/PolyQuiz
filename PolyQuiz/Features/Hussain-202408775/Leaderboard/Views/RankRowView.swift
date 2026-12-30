import SwiftUI

/// One player in the list, from place 4 down.
struct PolyRankRowView: View {
    let entry: PolyRankEntry

    var body: some View {
        HStack(spacing: 12) {
            Text("\(entry.rank)")
                .font(.headline.bold())
                .frame(width: 32)

            Text(String(entry.name.prefix(1)))
                .font(.subheadline.bold())
                .frame(width: 38, height: 38)
                .background(entry.isCurrentUser ? Theme.cyan.opacity(0.35) : Theme.background)
                .clipShape(Circle())
                .overlay(Circle().stroke(Theme.outline, lineWidth: 1.5))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(entry.name).font(.subheadline.bold())
                    if entry.isCurrentUser {
                        Text("YOU")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.selected)
                            .foregroundStyle(Theme.onSelected)
                            .clipShape(Capsule())
                    }
                }
                Text(entry.gamesPlayed == 1 ? "1 game" : "\(entry.gamesPlayed) games")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("\(entry.points) pts")
                .font(.subheadline.bold())
        }
        .padding(12)
        .background(entry.isCurrentUser ? Theme.cyan.opacity(0.14) : Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.outline, lineWidth: 1.6))
    }
}

/// Sheet about one player: stats, profile, add friend and report.
struct PlayerQuickSheet: View {
    let player: PolyRankEntry
    let isFriend: Bool
    let onToggleFriend: () async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text(String(player.name.prefix(1)))
                    .font(.title.bold())
                    .frame(width: 72, height: 72)
                    .background(Theme.cyan.opacity(0.25), in: Circle())
                    .overlay(Circle().stroke(Theme.outline, lineWidth: Theme.border))
                    .accessibilityHidden(true)
                Text(player.name).font(.title2.bold())
                Text("Rank #\(player.rank) • \(player.points) pts")
                    .foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    stat("\(player.gamesPlayed)", label: "Games")
                    stat(player.winRateText, label: "Win rate")
                }
                NavigationLink("View Profile") { PublicProfileView(userID: player.id) }
                    .buttonStyle(PQPrimaryButtonStyle())
                if !player.isCurrentUser {
                    Button(isFriend ? "Remove Friend" : "Add Friend") {
                        Task {
                            isSaving = true
                            await onToggleFriend()
                            isSaving = false
                        }
                    }
                    .buttonStyle(PQSecondaryButtonStyle())
                    .disabled(isSaving)
                    ReportUserButton(userID: player.id, name: player.name)
                }
            }
            .padding()
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.sheet.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.fraction(0.65), .large])
        .presentationBackground(Theme.sheet)
    }

    /// One number with its label.
    private func stat(_ value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .pqCard(shadow: false)
        .accessibilityElement(children: .combine)
    }
}
