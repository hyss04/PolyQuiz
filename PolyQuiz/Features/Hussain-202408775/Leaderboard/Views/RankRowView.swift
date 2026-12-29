import SwiftUI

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
                .background(entry.isCurrentUser ? Color.cyan.opacity(0.35) : Color(.secondarySystemBackground))
                .clipShape(Circle())
                .overlay(Circle().stroke(Theme.ink, lineWidth: 1.5))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(entry.name).font(.subheadline.bold())
                    if entry.isCurrentUser {
                        Text("YOU")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.ink)
                            .foregroundStyle(Theme.background)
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
        .background(entry.isCurrentUser ? Color.cyan.opacity(0.14) : Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.ink, lineWidth: 1.6))
    }
}

struct PlayerQuickSheet: View {
    let player: PolyRankEntry
    let isFriend: Bool
    let onToggleFriend: () async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text(player.name).font(.title2.bold())
                Text("Rank #\(player.rank) • \(player.points) pts")
                    .foregroundStyle(.secondary)
                HStack(spacing: 24) {
                    VStack { Text("\(player.gamesPlayed)").bold(); Text("Games").font(.caption) }
                    VStack { Text(player.winRateText).bold(); Text("Win rate").font(.caption) }
                }
                NavigationLink("View Profile") { PublicProfileView(userID: player.id) }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.navy)
                if !player.isCurrentUser {
                    Button(isFriend ? "Remove Friend" : "Add Friend") {
                        Task {
                            isSaving = true
                            await onToggleFriend()
                            isSaving = false
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isSaving)
                }
                Button("Close") { dismiss() }
            }
            .padding()
        }
    }
}
