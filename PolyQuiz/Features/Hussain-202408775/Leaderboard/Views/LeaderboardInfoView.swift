import SwiftUI

/// How points and rankings work, opened from the info button on the leaderboard.
struct LeaderboardInfoView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Group {
                row("star", "Points", "You get \(LeaderboardScore.pointsPerCorrectAnswer) points for every correct answer in a saved game. Rooms and tournaments add their speed bonus, up to 50 points for each question.")
                row("trophy", "Top three", "The three players with the most points stand on the podium. Everyone else is in the list below. Players with the same points share a rank.")
                row("calendar", "Weekly and monthly", "Weekly points start again every Monday and monthly points on the 1st. All-time points never reset.")
                row("clock", "Daily refresh", "The leaderboard refreshes every day at 12 AM, Bahrain time. You can also pull down to refresh it.")
                row("person.2", "Friends", "Open Friends to compare yourself with the players you added. Tap a player, or \u{201C}Find and add friends\u{201D}, to add someone.")
                row("eye.slash", "Privacy", "Turn off \u{201C}Show my stats to other players\u{201D} in Settings to leave the leaderboard.")
                }
                .listRowBackground(Theme.surface)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("How It Works")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    /// One rule with its icon.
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
