//
//  Rooms.swift
//  PolyQuiz
//
//  Feature 3: Real-Time Multiplayer Quiz Room (Jaffar Abdulrasool - 202300694)
//

import SwiftUI
import FirebaseFirestore

// MARK: - Model

struct Room: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var code: String
    var hostName: String
    var category: Category
    var difficulty: Difficulty
    var maxPlayers: Int
    var questionCount: Int
    var isPrivate: Bool
    var players: [RoomPlayer]
    var status: Status = .waiting

    var isFull: Bool { players.count >= maxPlayers }
    var allReady: Bool { !players.isEmpty && players.allSatisfy { $0.isReady } }

    enum Category: String, Codable, CaseIterable, Identifiable {
        case reasoning = "Reasoning"
        case memory    = "Memory"
        case language  = "Language"
        case general   = "General Knowledge"
        case bahrain   = "Bahrain"
        case science   = "Science"
        var id: String { rawValue }
    }

    enum Difficulty: String, Codable, CaseIterable, Identifiable {
        case easy = "Easy", medium = "Medium", hard = "Hard"
        var id: String { rawValue }
    }

    enum Status: String, Codable {
        case waiting, playing, finished
    }
}

struct RoomPlayer: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var name: String
    var isHost = false
    var isReady = false
    var score = 0
}

// MARK: - Helpers & sample data

extension Room {
    /// Letters and numbers the code can use.
    /// 0/O and 1/I/L are left out because they look alike.
    static let codeCharacters = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    /// Random code with letters and numbers, e.g. "K7Q2".
    static func makeCode(length: Int = 4) -> String {
        String((0..<length).map { _ in codeCharacters.randomElement()! })
    }

    static let sample = Room(
        code: "K7Q2",
        hostName: "You",
        category: .general,
        difficulty: .medium,
        maxPlayers: 6,
        questionCount: 10,
        isPrivate: false,
        players: [
            RoomPlayer(name: "You", isHost: true, isReady: true),
            RoomPlayer(name: "Noor", isReady: true),
            RoomPlayer(name: "Khalid", isReady: true),
            RoomPlayer(name: "Maryam")
        ]
    )

    static var sampleAllReady: Room {
        var room = sample
        for index in room.players.indices {
            room.players[index].isReady = true
        }
        return room
    }

    /// Sample room to join with code K7Q2 (Noor is the host).
    static let sampleToJoin = Room(
        code: "K7Q2",
        hostName: "Noor",
        category: .general,
        difficulty: .medium,
        maxPlayers: 6,
        questionCount: 5,
        isPrivate: false,
        players: [
            RoomPlayer(name: "Noor", isHost: true, isReady: true),
            RoomPlayer(name: "Khalid", isReady: true),
            RoomPlayer(name: "Maryam", isReady: true)
        ]
    )
}

// MARK: - Shared UI for Rooms & Tournaments

struct GameButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, destructive }
    var kind: Kind = .primary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(kind == .secondary ? Theme.ink : .white)
            .frame(maxWidth: .infinity, minHeight: 48)
            .pqCard(fill: fill, shadow: !pressed)
            // the button "sinks" into its shadow when pressed
            .offset(x: pressed ? Theme.shadowOffset : 0,
                    y: pressed ? Theme.shadowOffset : 0)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.1), value: pressed)
    }

    private var fill: Color {
        switch kind {
        case .primary:     Theme.navy
        case .secondary:   Theme.surface
        case .destructive: Theme.danger
        }
    }
}

extension ButtonStyle where Self == GameButtonStyle {
    static var gamePrimary: GameButtonStyle { GameButtonStyle(kind: .primary) }
    static var gameSecondary: GameButtonStyle { GameButtonStyle(kind: .secondary) }
    static var gameDestructive: GameButtonStyle { GameButtonStyle(kind: .destructive) }
}

extension View {
    func gameNavBar(_ title: String) -> some View {
        self
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.navy, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                Theme.cyan.frame(height: 4)
            }
            .background(Theme.background.ignoresSafeArea())
    }

    func gameListRow(top: CGFloat = 5) -> some View {
        self
            .listRowInsets(EdgeInsets(top: top, leading: 16, bottom: 5, trailing: 16))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

// MARK: - Banner (green / red / orange message at the top)

struct GameBanner: Equatable {
    enum Style { case success, error, warning }
    var title: String
    var message: String? = nil
    var style: Style = .success
}

extension View {
    func gameBanner(_ banner: Binding<GameBanner?>) -> some View {
        overlay(alignment: .top) {
            if let current = banner.wrappedValue {
                VStack(alignment: .leading, spacing: 2) {
                    Text(current.title).font(.subheadline.bold())
                    if let message = current.message {
                        Text(message).font(.caption)
                    }
                }
                .foregroundStyle(current.style == .warning ? Color.black : .white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .pqCard(fill: current.style == .success ? Theme.success
                            : current.style == .error ? Theme.danger : Theme.warning)
                .padding(.horizontal)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .accessibilityElement(children: .combine)
                .task(id: current) {
                    try? await Task.sleep(for: .seconds(2.5))
                    withAnimation { banner.wrappedValue = nil }
                }
            }
        }
        .animation(.spring(duration: 0.3), value: banner.wrappedValue)
    }
}

#Preview("Buttons & bar") {
    NavigationStack {
        VStack(spacing: 16) {
            Button("Create Room") {}.buttonStyle(.gamePrimary)
            Button("Invite Friends") {}.buttonStyle(.gameSecondary)
            Button("Cancel tournament") {}.buttonStyle(.gameDestructive)
            Button("Disabled") {}.buttonStyle(.gamePrimary).disabled(true)
            Spacer()
        }
        .padding()
        .gameNavBar("Quiz Room")
    }
}

// MARK: - Small controls (chips, segmented, stepper, avatar, badge)

struct GameChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .foregroundStyle(isSelected ? Color(.systemBackground) : Theme.ink)
                .background(isSelected ? Theme.ink : Theme.surface, in: .capsule)
                .overlay(Capsule().stroke(Theme.ink, lineWidth: Theme.border))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct GameSegmented<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button { selection = option } label: {
                    Text(title(option))
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .foregroundStyle(selected ? Color(.systemBackground) : Theme.ink)
                        .background(selected ? Theme.ink : .clear, in: .rect(cornerRadius: 6))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .pqCard(shadow: false)
    }
}

struct GameStepperRow: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack {
            Button { value -= 1 } label: {
                Image(systemName: "minus").frame(width: 44, height: 44)
            }
            .disabled(value <= range.lowerBound)

            Spacer()
            Text("\(value)").font(.headline.monospacedDigit())
            Spacer()

            Button { value += 1 } label: {
                Image(systemName: "plus").frame(width: 44, height: 44)
            }
            .disabled(value >= range.upperBound)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 4)
        .pqCard(shadow: false)
        // VoiceOver: swipe up/down to change the value
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if value < range.upperBound { value += 1 }
            case .decrement: if value > range.lowerBound { value -= 1 }
            @unknown default: break
            }
        }
    }
}

/// Puts chips in rows and wraps to the next line when there's no space.
struct GameFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct GameAvatar: View {
    let name: String
    var size: CGFloat = 32

    var body: some View {
        Text(name.prefix(1).uppercased())
            .font(.system(size: size * 0.45, weight: .bold, design: .rounded))
            .foregroundStyle(Theme.ink)
            .frame(width: size, height: size)
            .background(Theme.highlight, in: .circle)
            .overlay(Circle().stroke(Theme.ink, lineWidth: Theme.border))
            .accessibilityHidden(true)
    }
}

struct ReadyBadge: View {
    let isReady: Bool

    var body: some View {
        Text(isReady ? "Ready" : "Waiting")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .foregroundStyle(isReady ? Color(.systemBackground) : Theme.ink)
            .background(isReady ? Theme.ink : .clear, in: .capsule)
            .overlay(Capsule().stroke(Theme.ink, lineWidth: 1))
    }
}

// MARK: - Create Room screen

struct CreateRoomView: View {
    var onCreate: (Room) -> Void = { _ in }

    @State private var category: Room.Category = .general
    @State private var difficulty: Room.Difficulty = .medium
    @State private var maxPlayers = 4
    @State private var questionCount = 5
    @State private var isPrivate = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                field("Category") {
                    GameFlowLayout(spacing: 8) {
                        ForEach(Room.Category.allCases) { item in
                            GameChip(title: item.rawValue, isSelected: category == item) {
                                category = item
                            }
                        }
                    }
                }

                field("Difficulty") {
                    GameSegmented(options: Room.Difficulty.allCases, selection: $difficulty) { $0.rawValue }
                }

                field("Max players") {
                    GameStepperRow(label: "Max players", value: $maxPlayers, range: 2...8)
                }

                field("Questions") {
                    // never more than the category has
                    GameStepperRow(label: "Questions", value: $questionCount,
                                   range: 5...max(5, QuestionBank.count(for: category)))
                }

                Toggle("Private room (invite only)", isOn: $isPrivate)
                    .font(.subheadline)
                    .tint(Theme.navy)
                    .padding(12)
                    .pqCard(shadow: false)

                Button("Create Room") { onCreate(makeRoom()) }
                    .buttonStyle(.gamePrimary)
                    .padding(.top, 8)
            }
            .padding()
            .frame(maxWidth: 600)          // keeps the form readable on iPad
            .frame(maxWidth: .infinity)
        }
        .gameNavBar("Create Room")
        .onChange(of: category) { _, category in
            questionCount = min(questionCount, max(5, QuestionBank.count(for: category)))
        }
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            content()
        }
    }

    private func makeRoom() -> Room {
        Room(code: Room.makeCode(),
             hostName: "You",
             category: category,
             difficulty: difficulty,
             maxPlayers: maxPlayers,
             questionCount: questionCount,
             isPrivate: isPrivate,
             players: [RoomPlayer(name: "You", isHost: true)])
    }
}

#Preview("Create Room") {
    NavigationStack {
        CreateRoomView()
    }
}

// MARK: - Join Room screen

struct JoinRoomView: View {
    var availableRooms: [Room] = [Room.sample]
    /// Finds the room in Firestore and joins it (nil = previews use availableRooms).
    var findRoom: ((String) async throws -> Room)? = nil
    var onJoined: (Room) -> Void = { _ in }
    var onCreateTapped: () -> Void = {}

    @State private var code = ""
    @State private var showError = false
    @State private var errorText = "Room not found. Check the code and try again."
    @State private var isJoining = false
    @FocusState private var codeFocused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Enter room code").font(.headline)
                    Text("Ask the host for the 4-character code (letters and numbers)")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    codeBoxes

                    if showError {
                        Label(errorText, systemImage: "exclamationmark.circle")
                            .font(.caption)
                            .foregroundStyle(Theme.danger)
                    }
                }
                .padding()
                .pqCard()

                Button(isJoining ? "Joining..." : "Join Room", action: join)
                    .buttonStyle(.gamePrimary)
                    .disabled(code.count < 4 || isJoining)

                HStack {
                    divider
                    Text("or").font(.caption).foregroundStyle(.secondary)
                    divider
                }

                Button("Create a room", action: onCreateTapped)
                    .buttonStyle(.gameSecondary)
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .gameNavBar("Join Room")
        .onAppear { codeFocused = true }
    }

    // 4 boxes on top of a hidden text field that receives the typing
    private var codeBoxes: some View {
        ZStack {
            TextField("Room code", text: $code)
                .keyboardType(.asciiCapable)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .focused($codeFocused)
                .opacity(0.01)
                .accessibilityLabel("Room code")
                .onChange(of: code) { _, newValue in
                    // keep only letters and numbers, in capitals, max 4
                    let cleaned = String(newValue.uppercased()
                        .filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
                        .prefix(4))
                    if cleaned != newValue { code = cleaned }
                    showError = false
                }

            HStack(spacing: 12) {
                ForEach(0..<4, id: \.self) { index in
                    codeBox(at: index)
                }
            }
            .accessibilityHidden(true)
        }
        .contentShape(.rect)
        .onTapGesture { codeFocused = true }
    }

    private func codeBox(at index: Int) -> some View {
        let characters = Array(code)
        let character = index < characters.count ? String(characters[index]) : ""
        let isNext = codeFocused && index == characters.count
        let color = showError ? Theme.danger : Theme.ink

        return Text(character.isEmpty && isNext ? "_" : character)
            .font(.title.bold().monospacedDigit())
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Theme.surface, in: .rect(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(color, lineWidth: Theme.border)
            )
    }

    private var divider: some View {
        Rectangle().fill(Color(.separator)).frame(height: 1)
    }

    private func join() {
        guard let findRoom else {
            // previews: sample rooms only
            if let room = availableRooms.first(where: { $0.code == code }) {
                onJoined(room)
            } else {
                show("Room not found. Check the code and try again.")
            }
            return
        }
        isJoining = true
        Task {
            do {
                onJoined(try await findRoom(code))
            } catch {
                show(error.localizedDescription)
            }
            isJoining = false
        }
    }

    private func show(_ message: String) {
        errorText = message
        withAnimation { showError = true }
    }
}

#Preview("Join Room") {
    NavigationStack {
        JoinRoomView()
    }
}

// MARK: - Lobby: ViewModel

@Observable
final class LobbyViewModel {
    var room: Room
    let myName: String
    let myID: String                 // Firebase user id ("" = sample data)
    var friends = ["Faisal", "Layla", "Ahmed"]     // sample friends
    var invited: Set<String> = []
    var roomClosed = false           // the host left, so the room was deleted
    var errorMessage: String?

    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private let firebase = GameFirebase.shared

    init(room: Room, myName: String = "You", myID: String = "") {
        self.room = room
        self.myName = myName
        self.myID = myID
    }

    var isOnline: Bool { !myID.isEmpty }
    var me: RoomPlayer? { room.players.first(where: isMe) }
    var isHost: Bool { me?.isHost ?? false }
    var amReady: Bool { me?.isReady ?? false }
    var canStart: Bool { isHost && room.allReady && room.players.count >= 2 }

    func isMe(_ player: RoomPlayer) -> Bool {
        isOnline ? player.id == myID : player.name == myName
    }

    // MARK: Live updates

    /// Every change in Firestore (players joining, Ready, scores, Start) updates `room`.
    func startListening() {
        guard isOnline, listener == nil else { return }
        listener = firebase.listenToRoom(code: room.code) { [weak self] room in
            guard let self else { return }
            if let room {
                self.room = room
            } else {
                self.roomClosed = true
            }
        }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }

    // MARK: Actions (change the screen straight away, then save to Firestore)

    func toggleReady() {
        guard let index = room.players.firstIndex(where: isMe) else { return }
        room.players[index].isReady.toggle()
        let ready = room.players[index].isReady
        save { [room, myID] in try await GameFirebase.shared.setReady(code: room.code, uid: myID, isReady: ready) }
    }

    func invite(_ friend: String) {
        invited.insert(friend)
    }

    /// Host: every phone in the room sees "playing" and starts the 3-2-1 countdown.
    func startGame() {
        room.status = .playing
        save { [room] in try await GameFirebase.shared.setStatus(code: room.code, .playing) }
    }

    /// My score after each question, so the other players see it in Live Scores.
    func updateMyScore(_ score: Int) {
        guard let index = room.players.firstIndex(where: isMe) else { return }
        room.players[index].score = score
        save { [room, myID] in try await GameFirebase.shared.setScore(code: room.code, uid: myID, score: score) }
    }

    /// "Play Again": same room, scores back to 0, players must be ready again.
    func resetForNewGame() {
        if isHost { room.status = .waiting }
        for index in room.players.indices where isMe(room.players[index]) {
            room.players[index].score = 0
            if !room.players[index].isHost {
                room.players[index].isReady = false
            }
        }
        save { [room, myID, isHost] in
            try await GameFirebase.shared.resetRoom(code: room.code, uid: myID, isHost: isHost)
        }
    }

    /// Leaving the room: a player is removed, the host deletes the room.
    func leave() {
        stopListening()
        save { [room, myID, isHost] in
            try await GameFirebase.shared.leaveRoom(code: room.code, uid: myID, isHost: isHost)
        }
    }

    private func save(_ work: @escaping () async throws -> Void) {
        guard isOnline else { return }          // sample data: nothing to save
        Task {
            do {
                try await work()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Lobby: View

struct LobbyView: View {
    @State var viewModel: LobbyViewModel
    var onStart: () -> Void = {}

    @State private var copied = false
    @State private var showInvite = false
    @State private var showCountdown = false
    @State private var banner: GameBanner?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            codeCard
                .gameListRow(top: 16)

            Text("Players (\(viewModel.room.players.count)/\(viewModel.room.maxPlayers))")
                .font(.headline)
                .gameListRow(top: 12)

            ForEach(viewModel.room.players) { player in
                playerRow(player)
                    .gameListRow()
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .safeAreaInset(edge: .bottom) { bottomButtons }
        .gameNavBar("Quiz Room")
        .gameBanner($banner)
        .sheet(isPresented: $showInvite) {
            InviteFriendsSheet(viewModel: viewModel) { name in
                banner = GameBanner(title: "Invitation sent",
                                    message: "\(name) was invited to your room.")
            }
            .presentationDetents([.medium])
        }
        .fullScreenCover(isPresented: $showCountdown) {
            // sample data has only 5 questions, so never say more than that
            CountdownView(questionCount: min(viewModel.room.questionCount, QuestionBank.count(for: viewModel.room.category))) {
                showCountdown = false
                onStart()
            }
        }
        .onChange(of: viewModel.room.status) { _, status in
            // Firestore: the host pressed Start, so every player starts the countdown too
            if status == .playing && !viewModel.isHost && !showCountdown {
                showCountdown = true
            }
        }
        .onChange(of: viewModel.errorMessage) { _, message in
            if let message {
                banner = GameBanner(title: "Something went wrong", message: message, style: .error)
                viewModel.errorMessage = nil
            }
        }
        .alert("Room closed", isPresented: $viewModel.roomClosed) {
            Button("OK") { dismiss() }
        } message: {
            Text("The host left, so this room was closed.")
        }
        .task(id: viewModel.room.allReady) {
            // sample data only (previews): the host "starts" 2 seconds after everyone is ready
            guard !viewModel.isOnline, !viewModel.isHost, viewModel.room.allReady else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled && viewModel.room.allReady {
                showCountdown = true
            }
        }
    }

    // Light-cyan card with the code
    private var codeCard: some View {
        let room = viewModel.room
        let spacedCode = room.code.map(String.init).joined(separator: " ")

        return VStack(spacing: 4) {
            Text("ROOM CODE")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(spacedCode)
                .font(.system(size: 34, weight: .heavy, design: .rounded))
            Text("\(room.category.rawValue) · \(room.difficulty.rawValue) · \(room.questionCount) questions")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .pqCard(fill: Theme.highlight)
        .accessibilityElement(children: .combine)
        .overlay(alignment: .topTrailing) {
            Button {
                UIPasteboard.general.string = room.code
                copied = true
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .padding(12)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.ink)
            .accessibilityLabel(copied ? "Code copied" : "Copy room code")
        }
    }

    private func playerRow(_ player: RoomPlayer) -> some View {
        HStack(spacing: 12) {
            GameAvatar(name: player.name)
            Text(player.isHost ? "\(player.name) (Host)" : player.name)
                .font(.subheadline.weight(.semibold))
            Spacer()
            ReadyBadge(isReady: player.isReady)
        }
        .padding(10)
        .pqCard(shadow: false)
        .accessibilityElement(children: .combine)
    }

    private var bottomButtons: some View {
        VStack(spacing: 10) {
            Button("Invite Friends") { showInvite = true }
                .buttonStyle(.gameSecondary)

            Button(mainTitle, action: mainAction)
                .buttonStyle(.gamePrimary)
                .disabled(mainDisabled)

            Text(viewModel.isHost ? "Start when all players are ready"
                                  : "Game starts when the host starts it")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .background(Theme.background)
    }

    // Host: "I'm Ready" → then "Start Game". Player: "I'm Ready" ↔ "Not Ready".
    private var mainTitle: String {
        if viewModel.isHost && viewModel.amReady { return "Start Game" }
        return viewModel.amReady ? "Not Ready" : "I'm Ready"
    }

    private var mainDisabled: Bool {
        viewModel.isHost && viewModel.amReady && !viewModel.canStart
    }

    private func mainAction() {
        if viewModel.isHost && viewModel.amReady {
            viewModel.startGame()
            showCountdown = true
        } else {
            viewModel.toggleReady()
        }
    }
}

// MARK: - Invite Friends sheet

struct InviteFriendsSheet: View {
    var viewModel: LobbyViewModel
    var onInvite: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Invite friends")
                .font(.headline)
                .padding(.top, 24)

            ForEach(viewModel.friends, id: \.self) { friend in
                let invited = viewModel.invited.contains(friend)

                HStack(spacing: 12) {
                    GameAvatar(name: friend)
                    Text(friend).font(.subheadline.weight(.semibold))
                    Spacer()
                    Button {
                        guard !invited else { return }
                        viewModel.invite(friend)
                        onInvite(friend)
                    } label: {
                        // the style is on the label itself (like GameChip) so it stays black
                        Text(invited ? "Invited" : "Invite")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .foregroundStyle(invited ? Color(.systemBackground) : Theme.ink)
                            .background(invited ? Theme.ink : Theme.surface, in: .capsule)
                            .overlay(Capsule().stroke(Theme.ink, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(invited ? "Already invited" : "Sends an invitation")
                }
                .padding(10)
                .pqCard(shadow: false)
            }

            Spacer()
        }
        .padding(.horizontal)
        .presentationDragIndicator(.visible)
    }
}

// MARK: - 3-2-1 Countdown

struct CountdownView: View {
    var questionCount: Int
    var onFinished: () -> Void

    @State private var number = 3

    var body: some View {
        ZStack {
            Theme.navy.ignoresSafeArea()

            VStack(spacing: 16) {
                Text("\(number)")
                    .font(.system(size: 140, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText(countsDown: true))
                Capsule()
                    .fill(Theme.cyan)
                    .frame(width: 90, height: 4)
                Text("Get ready!")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                Text("Question 1 of \(questionCount) starts now")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
        .accessibilityElement(children: .combine)
        .task {
            do {
                for _ in 0..<2 {
                    try await Task.sleep(for: .seconds(1))
                    withAnimation { number -= 1 }
                }
                try await Task.sleep(for: .seconds(1))
                onFinished()
            } catch {
                // screen was closed early - do nothing
            }
        }
    }
}

// MARK: - Lobby previews

#Preview("Lobby - host") {
    NavigationStack {
        LobbyView(viewModel: LobbyViewModel(room: .sample))
    }
}

#Preview("Lobby - player") {
    NavigationStack {
        LobbyView(viewModel: LobbyViewModel(room: .sample, myName: "Maryam"))
    }
}

#Preview("Lobby - all ready") {
    NavigationStack {
        LobbyView(viewModel: LobbyViewModel(room: .sampleAllReady))
    }
}

#Preview("Countdown") {
    CountdownView(questionCount: 10) { }
}

// MARK: - Game question (sample questions until the shared Question model is ready)

struct GameQuestion: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var text: String
    var options: [String]
    var correctIndex: Int
}

extension GameQuestion {
    static let samples: [GameQuestion] = [
        GameQuestion(text: "What is the capital of Bahrain?",
                     options: ["Manama", "Muharraq", "Riffa", "Isa Town"], correctIndex: 0),
        GameQuestion(text: "Which planet is known as the Red Planet?",
                     options: ["Venus", "Mars", "Jupiter", "Saturn"], correctIndex: 1),
        GameQuestion(text: "How many sides does a hexagon have?",
                     options: ["5", "6", "7", "8"], correctIndex: 1),
        GameQuestion(text: "What is H₂O commonly called?",
                     options: ["Salt", "Oxygen", "Water", "Hydrogen"], correctIndex: 2),
        GameQuestion(text: "Which is the largest ocean on Earth?",
                     options: ["Atlantic", "Indian", "Arctic", "Pacific"], correctIndex: 3)
    ]
}

/// One answered question (`selected` is nil when the time ran out).
struct GameAnswer: Hashable {
    var question: String
    var selected: String?
    var correct: String
}

// MARK: - Game: ViewModel

@Observable
final class GameViewModel {
    enum Phase { case answering, waiting, revealed, timeUp }

    let questions: [GameQuestion]
    let timeLimit: Int
    let playerCount: Int

    private(set) var index = 0
    private(set) var timeLeft: Int
    private(set) var selected: Int?
    private(set) var phase: Phase = .answering
    private(set) var score = 0
    private(set) var lastPoints = 0
    private(set) var answered = 0          // how many players answered this question
    /// My answers, saved to my Profile history when the game ends.
    private(set) var answers: [GameAnswer] = []

    init(questions: [GameQuestion] = GameQuestion.samples, timeLimit: Int = 15, playerCount: Int = 4) {
        self.questions = questions
        self.timeLimit = timeLimit
        self.playerCount = playerCount
        self.timeLeft = timeLimit
    }

    var question: GameQuestion { questions[index] }
    var isLastQuestion: Bool { index == questions.count - 1 }
    var progress: Double { Double(index + 1) / Double(questions.count) }
    var answeredCorrectly: Bool { selected == question.correctIndex }

    /// Called once per second by the view.
    func tick() {
        guard phase == .answering, timeLeft > 0 else { return }
        timeLeft -= 1

        // sample data: another player answers every 3 seconds
        if (timeLimit - timeLeft) % 3 == 0 && answered < playerCount - 1 {
            answered += 1
        }

        if timeLeft == 0 {
            lastPoints = 0
            phase = .timeUp
            record(nil)
        }
    }

    func select(_ option: Int) {
        guard phase == .answering else { return }
        selected = option
        answered += 1
        phase = .waiting
    }

    /// Shows the correct answer. Scoring: 100 for correct + up to 50 for speed.
    func reveal() {
        guard phase == .waiting else { return }
        if answeredCorrectly {
            lastPoints = 100 + 50 * timeLeft / timeLimit
            score += lastPoints
        } else {
            lastPoints = 0
        }
        phase = .revealed
        record(selected)
    }

    private func record(_ option: Int?) {
        answers.append(GameAnswer(question: question.text,
                                  selected: option.map { question.options[$0] },
                                  correct: question.options[question.correctIndex]))
    }

    func nextQuestion() {
        guard !isLastQuestion else { return }
        index += 1
        timeLeft = timeLimit
        selected = nil
        answered = 0
        lastPoints = 0
        phase = .answering
    }
}

// MARK: - Question screen

struct QuestionView: View {
    @State var viewModel: GameViewModel
    var onQuestionDone: (() -> Void)? = nil     // later: go to Live Scores
    var onQuit: () -> Void = {}

    private let letters = ["A", "B", "C", "D"]

    var body: some View {
        VStack(spacing: 16) {
            header

            ProgressView(value: viewModel.progress)
                .tint(Theme.navy)
                .accessibilityLabel("Progress")

            Text(viewModel.question.text)
                .font(.title3.bold())
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 110)
                .padding()
                .pqCard()

            VStack(spacing: 10) {
                ForEach(viewModel.question.options.indices, id: \.self) { index in
                    answerRow(index)
                }
            }

            HStack {
                Text("\(viewModel.answered)/\(viewModel.playerCount) answered")
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Score \(viewModel.score.formatted())")
                    .bold()
            }
            .font(.caption)

            statusArea

            Spacer(minLength: 0)
        }
        .padding()
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task(id: viewModel.phase) { await runPhase() }
    }

    // MARK: Header (X, title, timer)

    private var header: some View {
        ZStack {
            Text("Question \(viewModel.index + 1) of \(viewModel.questions.count)")
                .font(.subheadline.bold())

            HStack {
                Button(action: onQuit) {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Leave game")

                Spacer()

                let urgent = viewModel.timeLeft <= 5
                Text("\(viewModel.timeLeft)")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(urgent ? Theme.danger : Theme.ink)
                    .frame(width: 40, height: 40)
                    .overlay(Circle().stroke(urgent ? Theme.danger : Theme.ink, lineWidth: 2))
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.default, value: viewModel.timeLeft)
                    .accessibilityLabel("\(viewModel.timeLeft) seconds left")
            }
        }
    }

    // MARK: Answer rows

    private struct RowStyle {
        var fill: Color = Theme.surface
        var text: Color = Theme.ink
        var shadow = true
        var dimmed = false
        var icon: String? = nil
    }

    private func rowStyle(_ index: Int) -> RowStyle {
        let isSelected = viewModel.selected == index
        let isCorrect = viewModel.question.correctIndex == index
        let dim = RowStyle(fill: Theme.muted, shadow: false, dimmed: true)

        switch viewModel.phase {
        case .answering:
            return RowStyle()
        case .waiting:
            return isSelected ? RowStyle(fill: Theme.navy, text: .white) : dim
        case .revealed:
            if isCorrect { return RowStyle(fill: Theme.success, text: .white, icon: "checkmark") }
            if isSelected { return RowStyle(fill: Theme.danger, text: .white, icon: "xmark") }
            return dim
        case .timeUp:
            return dim
        }
    }

    private func answerRow(_ index: Int) -> some View {
        let style = rowStyle(index)
        let option = viewModel.question.options[index]

        return Button { viewModel.select(index) } label: {
            HStack(spacing: 12) {
                Text(letters[index])
                    .font(.caption.bold())
                    .foregroundStyle(Theme.ink)
                    .frame(width: 26, height: 26)
                    .background(Theme.surface, in: .rect(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.ink, lineWidth: 1))

                Text(option)
                    .font(.subheadline.weight(.semibold))

                Spacer()

                if let icon = style.icon {
                    Image(systemName: icon).font(.subheadline.bold())
                }
            }
            .foregroundStyle(style.text)
            .padding(.horizontal, 12)
            .frame(minHeight: 50)
            .pqCard(fill: style.fill, shadow: style.shadow)
            .opacity(style.dimmed ? 0.55 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(letters[index]), \(option)")
        .accessibilityValue(accessibilityState(index))
    }

    private func accessibilityState(_ index: Int) -> String {
        switch viewModel.phase {
        case .answering: return ""
        case .waiting: return viewModel.selected == index ? "Your answer" : ""
        case .revealed, .timeUp:
            if viewModel.question.correctIndex == index { return "Correct answer" }
            return viewModel.selected == index ? "Your answer, wrong" : ""
        }
    }

    // MARK: Message under the answers

    @ViewBuilder
    private var statusArea: some View {
        switch viewModel.phase {
        case .answering:
            EmptyView()
        case .waiting:
            Text("Waiting for others…")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .revealed:
            if viewModel.answeredCorrectly {
                HStack {
                    Spacer()
                    Text("+\(viewModel.lastPoints)")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                        .background(Theme.success, in: .capsule)
                        .overlay(Capsule().stroke(Theme.ink, lineWidth: 1))
                }
            }
        case .timeUp:
            VStack(alignment: .leading, spacing: 2) {
                Text("Time's up!").font(.subheadline.bold())
                Text("No answer submitted for this question.").font(.caption)
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .pqCard(fill: Theme.warning)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: Timer & automatic steps

    private func runPhase() async {
        switch viewModel.phase {
        case .answering:
            while viewModel.phase == .answering {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                viewModel.tick()
            }
        case .waiting:
            // sample data: everyone else answers, then show the result
            try? await Task.sleep(for: .seconds(1.5))
            if Task.isCancelled { return }
            viewModel.reveal()
        case .revealed, .timeUp:
            // show the result for a moment, then move on
            try? await Task.sleep(for: .seconds(2.5))
            if Task.isCancelled { return }
            if let onQuestionDone {
                onQuestionDone()
            } else {
                viewModel.nextQuestion()
            }
        }
    }
}

#Preview("Question") {
    QuestionView(viewModel: GameViewModel())
}

#Preview("Question - 5 sec timer") {
    QuestionView(viewModel: GameViewModel(timeLimit: 5))
}

// MARK: - Live Scores screen

extension RoomPlayer {
    static let sampleScores: [RoomPlayer] = [
        RoomPlayer(name: "You", isHost: true, isReady: true, score: 3200),
        RoomPlayer(name: "Noor", isReady: true, score: 2800),
        RoomPlayer(name: "Khalid", isReady: true, score: 2100),
        RoomPlayer(name: "Maryam", isReady: true, score: 1500)
    ]
}

struct LiveScoresView: View {
    var questionNumber: Int
    var correctAnswer: String
    var players: [RoomPlayer]
    var myName: String = "You"
    var isLastQuestion = false
    var onNext: () -> Void = {}

    @State private var secondsLeft = 5
    @State private var showRules = false

    private var ranked: [RoomPlayer] { players.sorted { $0.score > $1.score } }
    private var topScore: Int { max(ranked.first?.score ?? 1, 1) }

    var body: some View {
        List {
            Label("Correct answer: \(correctAnswer)", systemImage: "checkmark")
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .pqCard(fill: Theme.success)
                .gameListRow(top: 16)

            ForEach(Array(ranked.enumerated()), id: \.element.id) { position, player in
                scoreRow(rank: position + 1, player: player)
                    .gameListRow()
            }

            Text(isLastQuestion ? "Final results in \(secondsLeft)s"
                                : "Next question in \(secondsLeft)s")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .pqCard()
                .frame(maxWidth: .infinity)
                .gameListRow(top: 16)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .gameNavBar("Scores - Question \(questionNumber)")
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showRules = true } label: {
                    Image(systemName: "info.circle")
                }
                .accessibilityLabel("How scoring works")
            }
        }
        .sheet(isPresented: $showRules) {
            ScoringRulesSheet()
                .presentationDetents([.medium])
        }
        .task {
            do {
                while secondsLeft > 0 {
                    try await Task.sleep(for: .seconds(1))
                    if !showRules { secondsLeft -= 1 }   // pause while the rules are open
                }
                onNext()
            } catch {
                // screen was closed early – do nothing
            }
        }
    }

    private func scoreRow(rank: Int, player: RoomPlayer) -> some View {
        let isMe = player.name == myName
        let fraction = Double(player.score) / Double(topScore)

        return HStack(spacing: 12) {
            Text("\(rank)")
                .font(.headline)
                .frame(width: 20)

            GameAvatar(name: player.name)

            VStack(alignment: .leading, spacing: 6) {
                Text(player.name)
                    .font(.subheadline.weight(.semibold))

                // cyan bar: longest for the leader
                GeometryReader { geo in
                    Capsule()
                        .fill(Theme.cyan)
                        .frame(width: geo.size.width * fraction)
                }
                .frame(height: 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(player.score.formatted())
                .font(.subheadline.bold())
                .monospacedDigit()
        }
        .padding(12)
        .pqCard(fill: isMe ? Theme.highlight : Theme.surface, shadow: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rank \(rank), \(player.name), \(player.score) points")
    }
}

// MARK: - How scoring works (sheet)

struct ScoringRulesSheet: View {
    @Environment(\.dismiss) private var dismiss

    private struct Rule: Identifiable {
        let icon: String
        let color: Color
        let text: String
        var id: String { text }
    }

    private let rules = [
        Rule(icon: "checkmark", color: Theme.success, text: "Correct answer: 100 points"),
        Rule(icon: "bolt.fill", color: Theme.warning, text: "Speed bonus: up to +50 for fast answers"),
        Rule(icon: "xmark", color: Theme.danger, text: "Wrong or no answer: 0 points"),
        Rule(icon: "clock", color: Theme.ink, text: "Tie-break: fastest total answer time"),
        Rule(icon: "chart.bar.fill", color: Theme.ink, text: "Ranking counts live rooms and tournaments"),
        Rule(icon: "trophy", color: Theme.ink, text: "Winning = 1st place in a room")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("How scoring works")
                .font(.headline)
                .padding(.top, 24)

            ForEach(rules) { rule in
                Label {
                    Text(rule.text).font(.subheadline)
                } icon: {
                    Image(systemName: rule.icon).foregroundStyle(rule.color)
                }
            }

            
            Spacer()

            Button("Got it") { dismiss() }
                .buttonStyle(.gamePrimary)
        }
        .padding()
        .presentationDragIndicator(.visible)
    }
}

#Preview("Live Scores") {
    NavigationStack {
        LiveScoresView(questionNumber: 3,
                       correctAnswer: "A. Manama",
                       players: RoomPlayer.sampleScores)
    }
}

#Preview("Scoring rules") {
    ScoringRulesSheet()
}

// MARK: - Final Results screen

extension RoomPlayer {
    static let sampleFinal: [RoomPlayer] = [
        RoomPlayer(name: "You", isHost: true, isReady: true, score: 9200),
        RoomPlayer(name: "Noor", isReady: true, score: 8400),
        RoomPlayer(name: "Khalid", isReady: true, score: 7100),
        RoomPlayer(name: "Maryam", isReady: true, score: 5300)
    ]
}

struct FinalResultsView: View {
    var players: [RoomPlayer]
    var myName: String = "You"
    var onPlayAgain: () -> Void = {}
    var onHome: () -> Void = {}
    var playAgainTitle = "Play Again"       // tournaments use other titles
    var homeTitle = "Back to Home"
    var title = "WINNER!"                   // tournament rounds say "ROUND DONE!"

    @State private var appeared = false
    @State private var showRules = false

    private var ranked: [RoomPlayer] { players.sorted { $0.score > $1.score } }

    var body: some View {
        List {
            winnerBurst
                .gameListRow(top: 8)

            ForEach(Array(ranked.enumerated()), id: \.element.id) { position, player in
                resultRow(rank: position + 1, player: player)
                    .gameListRow()
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .safeAreaInset(edge: .bottom) { bottomButtons }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .topTrailing) {
            Button { showRules = true } label: {
                Image(systemName: "info.circle")
                    .font(.title3)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.ink)
            .padding(.trailing, 8)
            .accessibilityLabel("How scoring works")
        }
        .sheet(isPresented: $showRules) {
            ScoringRulesSheet()
                .presentationDetents([.medium])
        }
        .onAppear {
            withAnimation(.spring(duration: 0.6, bounce: 0.4)) { appeared = true }
        }
    }

    // MARK: Cyan burst with "WINNER!" and the podium

    private var winnerBurst: some View {
        ZStack {
            StarburstShape()
                .fill(Theme.cyan)
                .overlay(StarburstShape().stroke(Theme.ink, lineWidth: Theme.border))

            VStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black, radius: 0, x: 2, y: 2)

                HStack(alignment: .bottom, spacing: 0) {
                    podiumColumn(rank: 2, height: 64)
                    podiumColumn(rank: 1, height: 92)
                    podiumColumn(rank: 3, height: 48)
                }
            }
            .padding(.top, 8)
        }
        .frame(height: 340)
        .scaleEffect(appeared ? 1 : 0.6)
        .opacity(appeared ? 1 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(winnerLabel)
    }

    private func podiumColumn(rank: Int, height: CGFloat) -> some View {
        let player: RoomPlayer? = ranked.indices.contains(rank - 1) ? ranked[rank - 1] : nil

        return VStack(spacing: 6) {
            GameAvatar(name: player?.name ?? "?", size: 36)

            Text("\(rank)")
                .font(.title.bold())
                .foregroundStyle(Theme.ink)
                .frame(width: 76, height: height)
                .background(rank == 1 ? Theme.highlight : Theme.surface)
                .overlay(Rectangle().stroke(Theme.ink, lineWidth: Theme.border))

            VStack(spacing: 0) {
                Text(player?.name ?? "-")
                    .font(.caption.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: 84)
                Text(player?.score.formatted() ?? "")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(Theme.ink)
        }
        .opacity(player == nil ? 0 : 1)
    }

    private var winnerLabel: String {
        guard let winner = ranked.first else { return "No results" }
        if title != "WINNER!" { return "\(title.capitalized) \(winner.name), \(winner.score) points" }
        return "Winner: \(winner.name) with \(winner.score) points"
    }

    // MARK: Ranked list

    private func resultRow(rank: Int, player: RoomPlayer) -> some View {
        let isMe = player.name == myName

        return HStack(spacing: 12) {
            Text("\(rank)")
                .font(.subheadline.bold())
                .frame(width: 20)
            Text(player.name)
                .font(.subheadline.weight(.semibold))
            Spacer()
            Text(player.score.formatted())
                .font(.subheadline.bold())
                .monospacedDigit()
        }
        .padding(12)
        .pqCard(fill: isMe ? Theme.highlight : Theme.surface, shadow: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rank \(rank), \(player.name), \(player.score) points")
    }

    private var bottomButtons: some View {
        VStack(spacing: 10) {
            Button(playAgainTitle, action: onPlayAgain)
                .buttonStyle(.gamePrimary)
            Button(homeTitle, action: onHome)
                .buttonStyle(.gameSecondary)
        }
        .padding()
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .background(Theme.background)
    }
}

/// Spiky "burst" shape behind WINNER!
struct StarburstShape: Shape {
    var points = 18
    var innerRatio: CGFloat = 0.8

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * innerRatio
        var path = Path()

        for i in 0..<(points * 2) {
            let angle = Double(i) * .pi / Double(points) - .pi / 2
            let radius = i.isMultiple(of: 2) ? outer : inner
            let point = CGPoint(x: center.x + CGFloat(cos(angle)) * radius,
                                y: center.y + CGFloat(sin(angle)) * radius)
            if i == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

#Preview("Final Results") {
    NavigationStack {
        FinalResultsView(players: RoomPlayer.sampleFinal)
    }
}

// MARK: - Game flow (Question ⇄ Live Scores → Final Results)

struct GameFlowView: View {
    let myName: String
    var onPlayAgain: () -> Void
    var onHome: () -> Void
    var playAgainTitle = "Play Again"
    var homeTitle = "Back to Home"
    /// Called once with the final scores (tournaments save the round result).
    var onFinished: ([RoomPlayer]) -> Void = { _ in }
    /// A Firestore room. Scores come live from every phone instead of sample data.
    var lobby: LobbyViewModel?
    /// The logged-in player (F1). nil in previews, so nothing is saved there.
    @Environment(SessionStore.self) private var session: SessionStore?
    private let category: Room.Category
    private let difficulty: Room.Difficulty
    private let resultTitle: String
    @State private var gameID = UUID().uuidString
    /// Kept here, not in the question screen, so the question can end behind the alert.
    @State private var confirmQuit = false

    @State private var game: GameViewModel
    @State private var samplePlayers: [RoomPlayer]
    @State private var stage: Stage = .question

    /// Live players from Firestore, or sample players in previews and tournament rounds.
    private var players: [RoomPlayer] { lobby?.room.players ?? samplePlayers }

    private enum Stage { case question, scores, final }

    init(room: Room,
         myName: String,
         playAgainTitle: String = "Play Again",
         homeTitle: String = "Back to Home",
         onPlayAgain: @escaping () -> Void = {},
         onHome: @escaping () -> Void = {},
         onFinished: @escaping ([RoomPlayer]) -> Void = { _ in },
         lobby: LobbyViewModel? = nil,
         resultTitle: String = "WINNER!") {
        self.myName = myName
        self.category = room.category
        self.difficulty = room.difficulty
        self.resultTitle = resultTitle
        self.lobby = lobby
        self.playAgainTitle = playAgainTitle
        self.homeTitle = homeTitle
        self.onPlayAgain = onPlayAgain
        self.onHome = onHome
        self.onFinished = onFinished
        // approved quizzes or the built-in bank, same order on every phone
        let questions = QuestionBank.questions(category: room.category,
                                               count: room.questionCount, seed: room.code)
        _game = State(initialValue: GameViewModel(questions: questions,
                                                  playerCount: room.players.count))
        _samplePlayers = State(initialValue: room.players.map { player in
            var player = player
            player.score = 0
            return player
        })
    }

    var body: some View {
        stageView
            .alert("Leave the game?", isPresented: $confirmQuit) {
                Button("Leave", role: .destructive) {
                    // let the alert finish closing first, or the navigation back is ignored
                    Task {
                        try? await Task.sleep(for: .milliseconds(350))
                        onHome()
                    }
                }
                Button("Keep Playing", role: .cancel) {}
            } message: {
                Text("You will leave this game and can't come back to it.")
            }
    }

    @ViewBuilder
    private var stageView: some View {
        switch stage {
        case .question:
            QuestionView(viewModel: game, onQuestionDone: questionDone, onQuit: { confirmQuit = true })
        case .scores:
            LiveScoresView(questionNumber: game.index + 1,
                           correctAnswer: correctAnswerText,
                           players: players,
                           myName: myName,
                           isLastQuestion: game.isLastQuestion,
                           onNext: next)
                .id(game.index)
        case .final:
            FinalResultsView(players: players,
                             myName: myName,
                             onPlayAgain: onPlayAgain,
                             onHome: onHome,
                             playAgainTitle: playAgainTitle,
                             homeTitle: homeTitle,
                             title: resultTitle)
        }
    }

    private var correctAnswerText: String {
        let question = game.question
        let letter = ["A", "B", "C", "D"][question.correctIndex]
        return "\(letter). \(question.options[question.correctIndex])"
    }

    private func questionDone() {
        if let lobby {
            // Firestore: save my score, the other phones save theirs
            lobby.updateMyScore(game.score)
        } else {
            for index in samplePlayers.indices {
                if samplePlayers[index].name == myName {
                    samplePlayers[index].score = game.score
                } else if Bool.random() {
                    // sample data: other players sometimes get it right
                    samplePlayers[index].score += Int.random(in: 100...150)
                }
            }
        }
        stage = .scores
    }

    private func next() {
        if game.isLastQuestion {
            stage = .final
            onFinished(players)
            saveToHistory()
        } else {
            game.nextQuestion()
            stage = .question
        }
    }
}

extension GameFlowView {
    /// Adds the finished game to my Profile history (Yusuf's GameRecorder, F2).
    /// The place counts as a win only when other players played too.
    private func saveToHistory() {
        guard let session else { return }
        let scores = players.map { $0.name == myName ? game.score : $0.score }
        session.saveGame(gameID: gameID,
                         category: category.rawValue,
                         difficulty: difficulty.rawValue,
                         answers: game.answers.map {
                             AnsweredQuestion(question: $0.question, selected: $0.selected, correct: $0.correct)
                         },
                         place: GameResult.place(myScore: game.score, allScores: scores))
    }
}

// MARK: - Rooms flow (connects all the room screens)

enum RoomRoute: Hashable {
    case create, lobby, game
}

/// Keeps the navigation path and the current room for the whole flow.
@Observable
final class RoomsFlowViewModel {
    var path: [RoomRoute] = []
    var lobby: LobbyViewModel?
    var myName: String
    var myID = ""                       // Firebase user id ("" = sample data)
    var isCreating = false
    var errorMessage: String?

    @ObservationIgnored private let firebase = GameFirebase.shared

    init(myName: String = "You") {
        self.myName = myName
    }

    var isOnline: Bool { GameFirebase.isAvailable }

    /// Join Room looks the code up in Firestore and adds me to the room.
    func findRoom(code: String) async throws -> Room {
        let room = try await firebase.joinRoom(code: code)
        if let me = firebase.me {
            myID = me.uid
            myName = me.name
        }
        return room
    }

    /// Join Room → Lobby (you join as a player, not ready yet)
    func join(_ room: Room) {
        var room = room
        if !isOnline && !room.players.contains(where: { $0.name == myName }) {
            room.players.append(RoomPlayer(name: myName))
        }
        openLobby(room)
    }

    /// Create Room → saved in Firestore → Lobby (you are the host)
    func create(_ room: Room) {
        guard isOnline else {
            var room = room
            // sample data (previews): two players already joined so the host can start
            room.players.append(RoomPlayer(name: "Noor", isReady: true))
            room.players.append(RoomPlayer(name: "Khalid", isReady: true))
            openLobby(room)
            return
        }
        isCreating = true
        Task {
            do {
                let saved = try await firebase.createRoom(room)
                if let me = firebase.me {
                    myID = me.uid
                    myName = me.name
                }
                openLobby(saved)
            } catch {
                errorMessage = error.localizedDescription
            }
            isCreating = false
        }
    }

    private func openLobby(_ room: Room) {
        lobby?.stopListening()
        let lobby = LobbyViewModel(room: room, myName: myName, myID: isOnline ? myID : "")
        lobby.startListening()
        self.lobby = lobby
        path = [.lobby]
    }

    func startGame() {
        path.append(.game)
    }

    /// Final Results → Play Again → back to the same Lobby
    func playAgain() {
        lobby?.resetForNewGame()
        path = [.lobby]
    }

    func goHome() {
        path.removeAll()
    }

    /// Back on the Join screen: leave the room (the host closes it).
    func leaveRoom() {
        lobby?.leave()
        lobby = nil
    }
}

struct RoomsFlowView: View {
    /// Tells the Rooms tab when the first screen is showing (to show its picker).
    var isAtRoot: Binding<Bool>? = nil
    @State private var flow = RoomsFlowViewModel()

    var body: some View {
        NavigationStack(path: $flow.path) {
            JoinRoomView(availableRooms: [Room.sampleToJoin],
                         findRoom: findRoom,
                         onJoined: flow.join,
                         onCreateTapped: { flow.path.append(.create) })
                .navigationDestination(for: RoomRoute.self) { route in
                    destination(for: route)
                }
        }
        .onChange(of: flow.path) { _, path in
            if path.isEmpty { flow.leaveRoom() }
            isAtRoot?.wrappedValue = path.isEmpty
        }
        .alert("Could not create the room",
               isPresented: Binding(get: { flow.errorMessage != nil },
                                    set: { if !$0 { flow.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(flow.errorMessage ?? "")
        }
    }

    /// Online: Join Room asks Firestore. Previews: nil, so the sample room is used.
    private var findRoom: ((String) async throws -> Room)? {
        guard flow.isOnline else { return nil }
        let flow = flow
        return { code in try await flow.findRoom(code: code) }
    }

    @ViewBuilder
    private func destination(for route: RoomRoute) -> some View {
        switch route {
        case .create:
            CreateRoomView(onCreate: flow.create)
        case .lobby:
            if let lobby = flow.lobby {
                LobbyView(viewModel: lobby, onStart: flow.startGame)
            }
        case .game:
            if let lobby = flow.lobby {
                GameFlowView(room: lobby.room,
                             myName: flow.myName,
                             onPlayAgain: flow.playAgain,
                             onHome: flow.goHome,
                             lobby: lobby.isOnline ? lobby : nil)
            }
        }
    }
}

#Preview("Rooms - full flow") {
    RoomsFlowView()
}
