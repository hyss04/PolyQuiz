import SwiftUI
import Combine

struct PolyLeaderboardView: View {
    @StateObject private var viewModel = PolyLeaderboardViewModel()

    private let cyan = Color(red: 0.20, green: 0.85, blue: 0.96)
    private let navy = Color(red: 0.11, green: 0.17, blue: 0.36)

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

                VStack(spacing: 12) {
                    scopePicker
                    periodPicker

                    if viewModel.scope == .category {
                        categoryStrip
                    }

                    searchBar

                    contentBody
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                if viewModel.showWeeklyChampionModal {
                    weeklyChampionOverlay
                }
            }
            .navigationTitle("Leaderboard")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.showWeeklyChampionModal = true
                    } label: {
                        Image(systemName: "trophy.fill")
                            .foregroundStyle(navy)
                    }
                }
            }
            .sheet(item: $viewModel.selectedPlayer) { player in
                PlayerQuickSheet(
                    player: player,
                    requestSent: viewModel.sentRequestNames.contains(player.name),
                    onAddFriend: { viewModel.sendFriendRequest(to: player.name) }
                )
            }
            .task {
                if viewModel.entries.isEmpty {
                    viewModel.load()
                }
            }
        }
    }

    private var scopePicker: some View {
        HStack(spacing: 8) {
            ForEach(LeaderboardScope.allCases) { item in
                let active = viewModel.scope == item
                Button {
                    viewModel.scope = item
                    viewModel.load()
                } label: {
                    Text(item.rawValue)
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(active ? Color.black : Color.white)
                        .foregroundStyle(active ? Color.white : Color.black)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black, lineWidth: 1.8))
                }
            }
        }
    }

    private var periodPicker: some View {
        HStack(spacing: 8) {
            ForEach(LeaderboardPeriod.allCases) { p in
                let active = viewModel.period == p
                Button {
                    viewModel.period = p
                    viewModel.load()
                } label: {
                    Text(p.rawValue)
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(active ? cyan.opacity(0.35) : Color.white)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.black, lineWidth: 1.5))
                }
            }
        }
    }

    private var categoryStrip: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(QuizCategoryOption.allCases) { cat in
                        let selected = viewModel.selectedCategory == cat
                        Button(cat.rawValue) {
                            viewModel.selectedCategory = cat
                            viewModel.load()
                        }
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(selected ? navy : Color.white)
                        .foregroundStyle(selected ? .white : .black)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.black, lineWidth: 1.5))
                    }
                }
            }
            Text(viewModel.selectedCategory.resetCountdownText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search players...", text: $viewModel.searchText)
            if !viewModel.searchText.isEmpty {
                Button { viewModel.searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
            }
        }
        .padding(10)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black, lineWidth: 1.5))
    }

    @ViewBuilder
    private var contentBody: some View {
        switch viewModel.state {
        case .loading:
            VStack(spacing: 12) {
                Spacer()
                ProgressView("Loading rankings...")
                Spacer()
            }
        case .error(let message):
            VStack(spacing: 12) {
                Spacer()
                Image(systemName: "wifi.exclamationmark").font(.largeTitle)
                Text("Couldn't load rankings").font(.headline)
                Text(message).font(.subheadline).foregroundStyle(.secondary)
                Button("Retry") {
                    viewModel.simulateNetworkError = false
                    viewModel.load()
                }
                .buttonStyle(.borderedProminent)
                Spacer()
            }
        case .empty(let subtitle):
            VStack(spacing: 12) {
                Spacer()
                Image(systemName: "person.2.slash").font(.largeTitle)
                Text("No rankings yet").font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                Spacer()
            }
        case .loaded:
            ScrollView {
                VStack(spacing: 12) {
                    if viewModel.podiumEntries.count == 3 {
                        podiumSection(viewModel.podiumEntries)
                    }
                    ForEach(viewModel.filteredEntries) { entry in
                        PolyRankRowView(entry: entry)
                            .onTapGesture {
                                viewModel.selectedPlayer = entry
                            }
                    }
                }
                .padding(.bottom, 24)
            }
            .refreshable {
                viewModel.load()
            }
        }
    }

    private func podiumSection(_ topThree: [PolyRankEntry]) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            podiumColumn(entry: topThree[1], height: 78, fill: .white)
            podiumColumn(entry: topThree[0], height: 104, fill: cyan)
            podiumColumn(entry: topThree[2], height: 64, fill: .white)
        }
        .padding(.vertical, 6)
    }

    private func podiumColumn(entry: PolyRankEntry, height: CGFloat, fill: Color) -> some View {
        VStack(spacing: 6) {
            Text(String(entry.name.prefix(1)))
                .font(.headline.bold())
                .frame(width: 36, height: 36)
                .background(Color.white)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.black, lineWidth: 1.8))

            Text(entry.name)
                .font(.caption.bold())
                .lineLimit(1)

            VStack(spacing: 2) {
                Text("#\(entry.rank)").font(.headline.bold())
                Text("\(entry.points) pts").font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black, lineWidth: 1.8))
        }
    }

    private var weeklyChampionOverlay: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(navy)
                Text("Weekly Champion!")
                    .font(.title2.bold())
                Text("You finished #\(viewModel.currentUserEntry?.rank ?? 3) this week")
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Text("+150 XP")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(cyan.opacity(0.4))
                        .clipShape(Capsule())
                    Text("Top 3 title")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.orange.opacity(0.35))
                        .clipShape(Capsule())
                }
                Button("Awesome!") {
                    viewModel.showWeeklyChampionModal = false
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(navy)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(20)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.black, lineWidth: 2))
            .padding(24)
        }
    }
}

#Preview {
    PolyLeaderboardView()
}
