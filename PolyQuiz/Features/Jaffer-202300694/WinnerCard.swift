//
//  WinnerCard.swift
//  PolyQuiz
//
//  Feature 3 + 9: Rooms and Tournaments
//  The podium shown when a game, a round or a tournament ends.
//  A navy card in light and dark mode, so white and gold text is always easy to read.
//

import SwiftUI

/// Gold, silver and bronze. The same in light and dark mode, always with navy text on top.
enum Medal {
    static let gold   = Color(red: 1.00, green: 0.80, blue: 0.24)
    static let silver = Color(red: 0.84, green: 0.87, blue: 0.92)
    static let bronze = Color(red: 0.91, green: 0.64, blue: 0.40)

    /// nil below third place.
    static func color(rank: Int) -> Color? {
        switch rank {
        case 1: gold
        case 2: silver
        case 3: bronze
        default: nil
        }
    }
}

/// The place number in the results list, in a medal circle for the first three.
struct RankMedal: View {
    let rank: Int

    var body: some View {
        Text("\(rank)")
            .font(.subheadline.bold())
            .minimumScaleFactor(0.6)
            .foregroundStyle(Medal.color(rank: rank) == nil ? Theme.ink : Theme.navy)
            .frame(width: 28, height: 28)
            .background(Medal.color(rank: rank) ?? .clear, in: .circle)
    }
}

/// Navy card with the winner and the top three.
struct WinnerCard: View {
    /// One place on the podium.
    struct Entry: Identifiable {
        let id: String
        let name: String
        let points: Int
    }

    let title: String
    var prize: String?
    /// Best first. Only the first three stand on the podium.
    let entries: [Entry]

    var body: some View {
        VStack(spacing: 12) {
            trophy

            Text(title)
                .font(.system(.largeTitle, design: .rounded).weight(.black))
                .foregroundStyle(Medal.gold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            if let prize, !prize.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "gift")
                    Text("Prize: \(prize)")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.white.opacity(0.15), in: .capsule)
            }

            HStack(alignment: .bottom, spacing: 8) {
                // second, first, third, as on a real podium
                ForEach([2, 1, 3], id: \.self) { rank in
                    if entries.indices.contains(rank - 1) {
                        column(rank: rank, entry: entries[rank - 1])
                    }
                }
            }
            .padding(.top, 4)
        }
        .padding(.top, 20)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(Theme.navy)
        .clipShape(.rect(cornerRadius: Theme.radius))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.outline, lineWidth: Theme.border))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// Trophy on a cyan star.
    private var trophy: some View {
        ZStack {
            StarburstShape().fill(Theme.cyan)
            Image(systemName: "trophy.fill")
                .font(.system(size: 32))
                .foregroundStyle(Theme.navy)
        }
        .frame(width: 88, height: 88)
    }

    /// One step of the podium: name, score and medal colour.
    private func column(rank: Int, entry: Entry) -> some View {
        VStack(spacing: 6) {
            Text(entry.name.prefix(1).uppercased())
                .font(.system(size: rank == 1 ? 22 : 17, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.navy)
                .frame(width: rank == 1 ? 52 : 42, height: rank == 1 ? 52 : 42)
                .background(.white, in: .circle)
                .overlay(Circle().stroke(Medal.color(rank: rank) ?? .white, lineWidth: 3))

            Text(entry.name)
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text("\(entry.points.formatted()) pts")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.cyan)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text("\(rank)")
                .font(.title.bold())
                .foregroundStyle(Theme.navy)
                .frame(maxWidth: .infinity)
                .frame(height: [1: 92, 2: 64, 3: 44][rank] ?? 44)
                .background(Medal.color(rank: rank) ?? .white,
                            in: .rect(topLeadingRadius: 8, topTrailingRadius: 8))
        }
        .frame(maxWidth: 120)
    }
}

#Preview("Winner card") {
    WinnerCard(title: "WINNER!", entries: [
        .init(id: "1", name: "Hussain Alaali", points: 700),
        .init(id: "2", name: "Hasan Helal", points: 610),
        .init(id: "3", name: "Noor", points: 480)
    ])
    .padding()
}
