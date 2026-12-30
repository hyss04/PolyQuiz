# PolyQuiz

Multiplayer Knowledge & Challenge Platform — IT8108 Mobile Programming, Bahrain Polytechnic, group S2-G2.
SwiftUI + Firebase, MVVM, iPhone and iPad, light and dark mode.

## Running the project

1. Open `PolyQuiz.xcodeproj` in **Xcode 27.2** and wait for the Swift packages (Firebase) to finish loading.
2. Pick an **iOS 27.2** simulator (for example iPhone 18 Pro or iPad Pro 11-inch) and press **⌘R**.
   The app targets iOS 27.2, so iOS 27.0 simulators are not offered.
3. Run the unit tests with **⌘U** (target `PolyQuizTests`).

## Registration & Login · Player Profile & Progress History (Yusuf — 202305253)

Features 1 and 2 of the design document, plus the Home screen, launch screen and app icon.
Code: `PolyQuiz/Features/Yusuf-202305253/`.

### What they do

| Area | Screens |
|------|---------|
| Registration & Login | Sign Up (name, email, password + confirm, role, **agree to the Terms of Service** — required, readable again from Settings), Log In, field errors, wrong password, Forgot password + "Check your inbox", "Waiting for admin approval" for Quiz Creator / Challenge Host (with "Continue as Player"). The user stays logged in between launches. Admin accounts get an **Admin** tab in place of Ranks (placeholder until Feature 10). |
| Home | Greeting, daily challenge with a day streak, Join / Create Room, categories (Play now and the categories send the chosen category to Practice), live tournaments (empty until Feature 9), bell with an unread dot, avatar. |
| Profile | Photo, stats (games played, win rate, average score, streaks, questions, accuracy), milestone badges, Share my progress, quiz history → All Games (search, filters, grouped by month) → Game Review, My Progress (Swift Charts: week / month / all-time, by category, activity calendar), My Mistakes (every wrong answer by category, To fix / All), weekly goal ring, Monthly Recap ("Your December": games, accuracy, days played, strongest category, best game, change since last month, share image), Notifications (All / Unread, swipe to delete, read all). Everything updates live from Firestore. |
| Account | Settings (gear on Profile) opens Edit Profile (photo, username, favourite categories; asks before discarding changes) and Notifications, plus email verification, change email, daily reminder + time, weekly goal, Dark mode (Automatic / Light / Dark), "Show my stats to other players", Change Password, Delete account. |
| Public profile | Read-only profile of any player (photo, name, role, favourites, stats, badges; never the email). Open it with `PublicProfileView(userID:)` from the leaderboard or rooms; "How others see you" on Profile shows your own. |
| Daily reminder | Local notification at the time chosen in Settings, only on days you haven't played yet, naming today's challenge and your streak. |
| Home Screen widget | `PolyQuizWidget` (small and medium): day streak and today's challenge category. |

### Accounts and test data

Create an account with **Sign Up** (the Terms of Service must be accepted first; the date is saved as
`termsAcceptedAt` on the user's document). There are no built-in demo accounts or passwords in the app.
For testing, debug builds give accounts with an `@polyquiz.test` email address 10 sample games and 6 notifications the
first time their Profile opens, so every screen has data (these addresses can't receive email, so no verification
email is sent to them).

**Admin accounts:** nobody can sign up as Admin. To make someone an admin, open their `users/{uid}` document in the
Firebase console (Firestore → Data) and set `userRole` to `Admin`.

### Architecture (MVVM)

- **Views:** `Auth.swift` (all login screens), `Home.swift`, `Profile.swift` (all profile / account screens).
- **ViewModels** (`ViewModels/`, `@Observable`): one per screen — `SignUpViewModel`, `LogInViewModel`,
  `ForgotPasswordViewModel`, `HomeViewModel`, `ProfileViewModel`, `EditProfileViewModel`, `ProgressViewModel`,
  `NotificationsViewModel`, `SettingsViewModel`, `ChangePasswordViewModel`, `PhotoCropViewModel`, `HistoryViewModel`,
  `MistakesViewModel`; pure helpers `ActivityCalendar` and `WeeklyGoal` (`ActivityGoalModels.swift`) and `MonthlyRecap`.
- **Services:** `SessionStore` (the logged-in user for the whole app, Firebase Auth), `ProfileService` (Firestore
  results and notifications), `CloudinaryUploader` (profile pictures), `ReminderService` (daily reminder,
  `UserNotifications`), `WidgetBridge` (sends the streak to the widget), `PublicProfileViewModel` + `PublicStatsSync`.
- **Widget:** `PolyQuizWidget/` (WidgetKit extension target) reads `PolyQuizShared/WidgetSnapshot.swift`, which both
  targets compile, from the App Group `group.Polytechnic.PolyQuiz` (entitlements: `PolyQuiz.entitlements`,
  `PolyQuizWidget.entitlements`).
- **Models:** `Core/Models/User.swift`, `Models/ProfileModels.swift` (`GameResult`, `AppNotification`).

Other screens read the logged-in user with `@Environment(SessionStore.self) var session` → `session.user`.

### Data

- **Firebase Auth** — email + password accounts, password reset emails.
- **Cloud Firestore** — `users/{uid}` (name, email, role, approval status, favourite categories, photo address),
  `users/{uid}/results/{id}` (one finished game) and `users/{uid}/notifications/{id}`.
  Results are private to their owner, so each player's app also keeps a small `publicStats` summary on their own
  `users/{uid}` document (games, wins, accuracy, best streak…), which is what the public profile reads. If the player turns off "Show my stats to other players", only
  badge-level information is written there (`PublicStats.privateVersion()`).
  Practice, Rooms and Tournaments save a finished game with one call, `session.saveGame(category:difficulty:answers:place:)`
  (`ViewModels/GameRecorder.swift`). It counts the score from the answers, updates the public stats, reminder and widget,
  and keeps the game on the phone if there is no connection (Firestore sends it later). The Profile stats,
  history, progress and Home streak update straight away (Firestore snapshot listeners wrapped in `AsyncThrowingStream`).
- **Cloudinary** — profile pictures only (the brief allows Cloudinary for media). The photo is cropped to
  512 × 512 on the phone and uploaded with **one `URLSession` request** to an *unsigned* upload preset, so there is
  **no extra library** and **no API secret in the app**; only the picture's web address is stored in Firestore.
  Small versions are requested with Cloudinary's URL options (`c_fill,g_face,w_…`).
- **Security rules (Firestore)** — anyone logged in can read `users/{uid}` (for public profiles). Only the owner can
  write it, and they cannot change their own `userRole` or `status` (except "Continue as Player" → Player + approved);
  a new account must be a Player (approved) or a Quiz Creator / Challenge Host (pending), never Admin. An Admin can
  update any user (to approve accounts) and add notifications for any user. `results` and `notifications` are owner-only.
  Other features add rules for their own collections in the same file.
- **On the device (UserDefaults / `@AppStorage`)** — reminder on/off and time, weekly goal, dark mode choice. The widget's copy of the streak and
  today's category lives in the App Group's UserDefaults and is cleared on log out.

### Apple Human Interface Guidelines

- **Standard iOS parts** where they fit: `NavigationStack`, `TabView`, `Form` (Edit Profile, Settings), `List`
  (All Games, Notifications, My Mistakes), `Menu`, `ShareLink`, `PhotosPicker`, system alerts and confirmation dialogs
  for anything that deletes or discards.
- **Touch targets** are at least 44 × 44 pt (icon buttons, chips, text links).
- **Dynamic Type:** all text uses text styles, and the two big numbers (wordmark, recap) use `@ScaledMetric`. At the
  largest accessibility sizes, rows turn into columns (`AdaptiveStack`), grids get wider tiles and Home's header drops
  its second line, so words are never broken into pieces.
- **VoiceOver:** icon-only buttons have labels ("Notifications", "Show password", "Clear search"…), cards are read as
  one element, decorative icons are hidden, headers are marked as headers.
- **Light and dark mode** everywhere (`Color.navyLink` switches navy ↔ cyan for contrast on black), plus a **Dark mode**
  setting (Automatic / Light / Dark) applied to the app's windows, so the status bar stays readable.
- **iPhone and iPad:** forms keep a readable width on iPad and the Profile uses two columns.

### Tests

`PolyQuizTests/` uses Swift Testing (123 tests): email / password validation, Sign Up and Change Password rules,
profile stats, streaks and badges, All Games filters and month groups, My Progress bars and categories, notification
filter and read-all, daily streak and category, photo crop maths, Cloudinary image addresses, the share image, and
Edit Profile (fake uploader, discard check), reminder planning, public profile stats and the widget's day rollover, mistakes (fixed / repeated), the activity
calendar grid, weekly goal counting, the private stats version, the monthly recap (month filter, comparison, days in a row, strongest category), the dark mode setting, the Terms of Service check and saving a finished game (score, place, offline) — no network needed.

### Known limits

- Deleting an account removes its Firestore data and login, but not its Cloudinary picture (that needs the
  API secret, which the app must not contain).
- The app is in English only (the language option from the Figma was removed).
- The Practice tab shows a placeholder until its owner's screen is merged.
- Home, Game Review and My Mistakes pass a `PracticeRequest` (category, number of questions, start now) to the Practice
  tab. It opens the quiz once the Practice screen reads `$practiceRequest` in `ContentView`.
- The widget uses an App Group. The simulator needs nothing extra; on a real iPhone the signing team must have the
  App Group `group.Polytechnic.PolyQuiz` (Signing & Capabilities in Xcode).
- `publicStats` is updated when the player opens the app, so another player sees the numbers from that player's last visit.

## Rooms & Tournaments (Jaffar — 202300694)

Features 3 (Real-Time Multiplayer Quiz Room) and 9 (Tournaments) of the design document.
Code: `PolyQuiz/Features/Jaffer-202300694/`. Both open from the **Rooms** tab; Join Room and Create Room on Home open it too.

### What they do

| Area | Screens |
|------|---------|
| Rooms | Create Room (category, difficulty, max players 2–8 and number of questions, typed or with − / +), a 4-character room code, Join Room, live lobby with Ready, 3-2-1 countdown, timed questions, live scores, final results with a podium, Play Again. |
| Tournaments (player) | Upcoming / Live / Finished lists, details, join and leave, play the live round, standings, winners. |
| My Tournaments (Challenge Host and Admin) | Create and edit (name, date, category, max players, 1–5 rounds, prize), publish, start, next round, announce winners, cancel. |

- **The host controls a room:** the host starts the game and opens each next question for every phone, once all players have finished the current one.
- **Lost connections:** every phone sends a heartbeat every 8 seconds. A player who is silent for about 25 seconds is
  removed so the game can go on. If the host is silent or leaves, the room closes and the players are told.
- **Scoring:** 100 points for a correct answer plus up to 50 for speed, so 150 at most for each question.
- Leaving a game or a tournament asks for confirmation. Finished games are saved to the player's Profile history.

### Architecture (MVVM)

- `Rooms.swift` — room models, `LobbyViewModel`, `GameViewModel`, `RoomsFlowViewModel` (navigation) and the room screens.
- `Tournaments.swift` — tournament models, view models and screens. Tournament rounds reuse the game screens from Rooms;
  each player plays a round alone, so the next question opens by itself.
- `GameFirebase.swift` — every Firestore read and write for both features (snapshot listeners for live updates).
- `QuestionBank.swift` — approved quizzes from Firestore, or 60 built-in questions while there are none. The room code is
  the seed of the shuffle, so every phone gets the same questions in the same order.
- `PlayHub.swift` — switches between Rooms, Tournaments and My Tournaments.

### Data

- `rooms/{code}` — settings, `status`, `currentQuestion` and a `players` map (name, ready, score, progress, heartbeat).
- `tournaments/{id}` — details, rounds, `status`, `playedRounds` and a `players` map with the score of each round.
- **Security rules:** only logged-in users can use rooms and tournaments. A tournament is created and deleted only by its host.

### Try it

Run the app on two simulators with two different accounts. Create a room on one, join with the code on the other, press
**I'm Ready** on both, then **Start Game** on the host's phone. A tournament needs a Challenge Host account (approved by an
admin) and at least two players. `RoomTests` covers typed numbers, lost connections and the question order.

### Known limits

- Friends in "Invite Friends" are sample names; share the room code instead.
- Reading approved quizzes needs a Firestore read rule for `quizzes`; until then the built-in questions are used.

## Leaderboard & AI Question Generator (Hussain — 202408775)

| Screen | What it does |
|---|---|
| Leaderboard (Ranks tab) | Ranks players by Global, Friends or Category, and by week, month or all time. Search, top-three podium, and tap a player to see their profile or add them as a friend. |
| AI Generator (Home, Quiz Creators only) | Writes questions about a topic with Gemini (Firebase AI Logic). Each question can be generated again, then the quiz is saved to `quizzes` as Pending for an admin to approve. |

- **Points:** 100 for each correct answer in any saved game. The week starts on Monday, Bahrain time.
- **Refresh:** when the tab opens, on pull to refresh, and every day at 12 AM Bahrain time.
- **Data:** each player's app saves its own totals in `users/{uid}.leaderboard`, because other players can't read
  someone's games. Friends are the ids in `users/{uid}.friendIDs`.
- **Privacy:** players who turn off "Show my stats to other players" are not listed.
- **AI on a simulator:** App Check needs the simulator's debug token, registered in the Firebase console.

### Known limits

- A player's weekly, monthly and category points appear after they open this version of the app once.
- Adding a friend is one-sided: the other player isn't asked to accept.

## Practice, Daily Challenge, Badges and Level & XP (Hasan — 202400787)

### Practice flow

`PracticeView` (categories) -> `PracticeSessionScreen` -> `PracticeQuestionView`
-> `PracticeResultView`. Rules live in `PracticeEngine` (80%+ levels up, under
40% levels down) and state in `PracticeSession`. Questions come from a
`QuestionProvider` and AI explanations from an `ExplanationProvider`; both
currently return sample data, so Firestore / Firebase AI can be plugged in
without changing any screen.

### Badges and Level & XP

`BadgesScreen` shows the grid. Tapping an unlocked badge opens `PinBadgeSheet`
(max `BadgeRules.maxPinned` = 3 pinned), a locked one opens `BadgeDetailView`
(progress, reward, "Go to ..." button), and the "New badge" banner opens
`BadgeUnlockedModal`. Pin and tab-switch logic lives in `AppSessionStore`
(`togglePin`, `selectedTab`); badge rules and hints live in `Badges.swift`.
`LevelXPScreen` reads XP from the session and uses `XPRules` for levels,
unlocks and earn rates.

### Daily Challenge

- `DailyStreak` (Core/Services): which days were completed, current/best streak,
  the Monday-Sunday row, once-a-day check. Pure value type, easy to unit-test.
- `DailyQuestionSet`: the same 5 questions for everyone on a given date (seeded by date).
- `XPRules.dailyChallengeXP`: 50 XP, +20 if the streak was already going, +10 if perfect
  (so 70 normally and 80 for a perfect day).
- `AppSessionStore.completeDailyChallenge` records the day, awards XP and returns a
  `DailyOutcome` for `PerfectDayView`. `DailyChallengeRunScreen` plays the questions
  with the normal Question screen, then swaps in the result.
- `BadgeEngine` (Badges/) turns stats into badge progress (streak badges, 100 Games,
  Perfect Score). `AppSessionStore.refreshBadges` shows the banner and pays the badge XP.

Finished games are saved to the player's history. Badges, XP and practice levels are still in memory (sample data).
