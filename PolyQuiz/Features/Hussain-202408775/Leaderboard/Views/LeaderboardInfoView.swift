import SwiftUI

/// How points and rankings work, opened from the info button on the leaderboard.
struct LeaderboardInfoView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                row("star", "Points", "You get \(LeaderboardScore.pointsPerCorrectAnswer) points for every correct answer in a saved game.")
                row("trophy", "Top three", "The three players with the most points stand on the podium. Everyone else is in the list below. Players with the same points share a rank.")
                row("calendar", "Weekly and monthly", "Weekly points start again every Monday and monthly points on the 1st. All-time points never reset.")
                row("clock", "Daily refresh", "The leaderboard refreshes every day at 12 AM, Bahrain time. You can also pull down to refresh it.")
                row("person.2", "Friends", "Tap a player to see their profile or add them as a friend, then open Friends to compare.")
                row("eye.slash", "Privacy", "Turn off \u{201C}Show my stats to other players\u{201D} in Settings to leave the leaderboard.")
            }
            .navigationTitle("How It Works")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func row(_ icon: String, _ title: String, _ text: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: icon).foregroundStyle(Theme.ink)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    LeaderboardInfoView()
}
