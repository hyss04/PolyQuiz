import SwiftUI
import Combine

/// The Ranks tab.
struct PolyLeaderboardView: View {
    @StateObject private var viewModel = PolyLeaderboardViewModel()
    @Environment(SessionStore.self) private var session
    @Environment(FriendsStore.self) private var friends: FriendsStore?
    @State private var showInfo = false

    private let cyan = Theme.cyan
    private let navy = Theme.action

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 12) {
                    scopePicker
                    periodPicker

                    if viewModel.scope == .category {
                        categoryStrip
                    }

                    if viewModel.scope == .friends {
                        NavigationLink { FriendsView() } label: {
                            Label("Find and add friends", systemImage: "person.badge.plus")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.navyLink)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }

                    Text(refreshText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    searchBar

                    contentBody
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                if viewModel.showChampion, let champion = viewModel.entries.first {
                    championOverlay(champion)
                }
            }
            .navigationTitle("Leaderboard")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showInfo = true } label: {
                        Image(systemName: "info.circle")
                    }
                    .accessibilityLabel("How the leaderboard works")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.showChampion = true
                    } label: {
                        Image(systemName: "trophy.fill")
                    }
                    .accessibilityLabel("Show the leader")
                    .disabled(viewModel.entries.isEmpty)
                }
            }
            .sheet(item: $viewModel.selectedPlayer) { player in
                PlayerQuickSheet(
                    player: player,
                    isFriend: viewModel.isFriend(player.id),
                    onToggleFriend: { await viewModel.toggleFriend(player.id) }
                )
            }
            .alert(
                "Something went wrong",
                isPresented: Binding(
                    get: { viewModel.errorMessage != nil && viewModel.selectedPlayer == nil },
                    set: { if !$0 { viewModel.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .sheet(isPresented: $showInfo) { LeaderboardInfoView() }
            .onChange(of: friends?.ids) { _, ids in
                if let ids { viewModel.friendsChanged(to: ids) }
            }
            .task(id: session.user?.id) {
                await reload()
                await refreshEveryMidnight()
            }
        }
    }

    private func reload() async {
        if let uid = session.user?.id { await viewModel.load(userID: uid) }
    }

    private func refreshEveryMidnight() async {
        while !Task.isCancelled {
            let wait = LeaderboardPeriod.nextMidnight().timeIntervalSinceNow + 1
            guard (try? await Task.sleep(for: .seconds(wait))) != nil else { return }
            await reload()
        }
    }

    private var refreshText: String {
        ["Refreshes daily at 12 AM", viewModel.period.resetText()].compactMap(\.self).joined(separator: " · ")
    }

    /// Global, Friends or Category.
    private var scopePicker: some View {
        HStack(spacing: 8) {
            ForEach(LeaderboardScope.allCases) { item in
                let active = viewModel.scope == item
                Button {
                    viewModel.scope = item
                } label: {
                    Text(item.rawValue)
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(active ? Theme.selected : Theme.surface)
                        .foregroundStyle(active ? Theme.onSelected : Theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.outline, lineWidth: 1.8))
                }
            }
        }
    }

    /// This week, this month or all time.
    private var periodPicker: some View {
        HStack(spacing: 8) {
            ForEach(LeaderboardPeriod.allCases) { p in
                let active = viewModel.period == p
                Button {
                    viewModel.period = p
                } label: {
                    Text(p.rawValue)
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(active ? cyan.opacity(0.35) : Theme.surface)
                        .foregroundStyle(Theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.outline, lineWidth: 1.5))
                }
            }
        }
    }

    /// The categories, shown only for the Category ranking.
    private var categoryStrip: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(QuizCategoryOption.allCases) { cat in
                        let selected = viewModel.selectedCategory == cat
                        Button(cat.rawValue) {
                            viewModel.selectedCategory = cat
                        }
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(selected ? navy : Theme.surface)
                        .foregroundStyle(selected ? .white : Theme.ink)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Theme.outline, lineWidth: 1.5))
                    }
                }
            }
        }
    }

    /// Search for a player.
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
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.outline, lineWidth: 1.5))
    }

    /// Loading, error, empty, or the podium and the list.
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
                    Task { await reload() }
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
                    if !viewModel.podiumEntries.isEmpty {
                        podiumSection(viewModel.podiumEntries)
                    }
                    ForEach(viewModel.listEntries) { entry in
                        Button { viewModel.selectedPlayer = entry } label: { PolyRankRowView(entry: entry) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.bottom, 24)
            }
            .refreshable {
                await reload()
            }
        }
    }

    private func podiumSection(_ topThree: [PolyRankEntry]) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            podiumPlace(1, in: topThree, height: 78, fill: Theme.surface)
            podiumPlace(0, in: topThree, height: 104, fill: cyan)
            podiumPlace(2, in: topThree, height: 64, fill: Theme.surface)
        }
        .padding(.vertical, 6)
    }

    /// One place on the podium, empty when there are not enough players.
    @ViewBuilder
    private func podiumPlace(_ index: Int, in topThree: [PolyRankEntry], height: CGFloat, fill: Color) -> some View {
        if topThree.indices.contains(index) {
            Button { viewModel.selectedPlayer = topThree[index] } label: {
                podiumColumn(entry: topThree[index], height: height, fill: fill)
            }
            .buttonStyle(.plain)
        } else {
            Color.clear.frame(maxWidth: .infinity).frame(height: height)
        }
    }

    /// The player's letter, name, points and step.
    private func podiumColumn(entry: PolyRankEntry, height: CGFloat, fill: Color) -> some View {
        VStack(spacing: 6) {
            Text(String(entry.name.prefix(1)))
                .font(.headline.bold())
                .frame(width: 36, height: 36)
                .background(Theme.surface)
                .clipShape(Circle())
                .overlay(Circle().stroke(Theme.outline, lineWidth: 1.8))

            Text(entry.isCurrentUser ? "\(entry.name) (You)" : entry.name)
                .font(.caption.bold())
                .lineLimit(1)

            VStack(spacing: 2) {
                Text("#\(entry.rank)").font(.headline.bold())
                Text("\(entry.points) pts").font(.caption2)
            }
            .foregroundStyle(fill == cyan ? Theme.navy : Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.outline, lineWidth: 1.8))
        }
    }

    /// Shows who is in the lead.
    private func championOverlay(_ champion: PolyRankEntry) -> some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.warning)
                Text(champion.isCurrentUser ? "You're in the lead!" : "\(champion.name) is in the lead")
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                Text("\(viewModel.period.rawValue) · \(champion.points) pts")
                    .foregroundStyle(.secondary)
                if let me = viewModel.currentUserEntry, me.id != champion.id {
                    Text("You're #\(me.rank) with \(me.points) pts")
                        .font(.subheadline.bold())
                }
                Button("OK") { viewModel.showChampion = false }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(navy)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(20)
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.outline, lineWidth: 2))
            .padding(24)
        }
    }
}

#Preview {
    PolyLeaderboardView()
        .environment(SessionStore.preview)
}
