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
                .overlay(Circle().stroke(Color.black, lineWidth: 1.5))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(entry.name).font(.subheadline.bold())
                    if entry.isCurrentUser {
                        Text("YOU")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.black)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                }
                Text(entry.isOnline ? "Online" : "\(entry.gamesPlayed) games")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("\(entry.points) pts")
                .font(.subheadline.bold())
        }
        .padding(12)
        .background(entry.isCurrentUser ? Color.cyan.opacity(0.14) : Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.black, lineWidth: 1.6))
    }
}

struct PlayerQuickSheet: View {
    let player: PolyRankEntry
    let requestSent: Bool
    let onAddFriend: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Text(player.name).font(.title2.bold())
            Text("Rank #\(player.rank) • \(player.points) pts")
                .foregroundStyle(.secondary)
            HStack(spacing: 24) {
                VStack { Text("\(player.gamesPlayed)").bold(); Text("Games").font(.caption) }
                VStack { Text("\(player.winRate)%").bold(); Text("Win rate").font(.caption) }
            }
            if !player.isCurrentUser {
                Button(requestSent ? "Request sent" : "Add Friend") {
                    onAddFriend()
                }
                .buttonStyle(.borderedProminent)
                .disabled(requestSent)
            }
            Button("Close") { dismiss() }
        }
        .padding()
    }
}
