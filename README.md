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
| Registration & Login | Sign Up (name, email, password + confirm, role), Log In, field errors, wrong password, Forgot password + "Check your inbox", "Waiting for admin approval" for Quiz Creator / Challenge Host (with "Continue as Player"). The user stays logged in between launches. |
| Home | Greeting, daily challenge with a day streak, Join / Create Room, categories, live tournaments (empty until Feature 9), bell with an unread dot, avatar. |
| Profile | Photo, stats (games played, win rate, average score, streaks, questions, accuracy), milestone badges, Share my progress, quiz history → All Games (search, filters, grouped by month) → Game Review, My Progress (Swift Charts: week / month / all-time, by category, activity calendar), My Mistakes (every wrong answer by category, To fix / All), weekly goal ring, Notifications (All / Unread, swipe to delete, read all). Everything updates live from Firestore. |
| Account | Edit Profile (photo, username, favourite categories, language; asks before discarding changes), Settings (email verification, change email, daily reminder + time, weekly goal, language, "Show my stats to other players"), Change Password, Delete account. |
| Public profile | Read-only profile of any player (photo, name, role, favourites, stats, badges; never the email). Open it with `PublicProfileView(userID:)` from the leaderboard or rooms; "How others see you" on Profile shows your own. |
| Daily reminder | Local notification at the time chosen in Settings, only on days you haven't played yet, naming today's challenge and your streak. |
| Home Screen widget | `PolyQuizWidget` (small and medium): day streak and today's challenge category. |

### Demo accounts (debug builds)

The Log In screen shows **Demo accounts** chips. The first time a chip is used the account is created in Firebase,
and demo accounts get sample games and notifications so every screen has data.

| Role | Email | Password |
|------|-------|----------|
| Player | `player@polyquiz.test` | `Player123` |
| Quiz Creator | `creator@polyquiz.test` | `Creator123` |
| Challenge Host | `host@polyquiz.test` | `Host1234` |
| Admin | `admin@polyquiz.test` | `Admin123` |

### Architecture (MVVM)

- **Views:** `Auth.swift` (all login screens), `Home.swift`, `Profile.swift` (all profile / account screens).
- **ViewModels** (`ViewModels/`, `@Observable`): one per screen — `SignUpViewModel`, `LogInViewModel`,
  `ForgotPasswordViewModel`, `HomeViewModel`, `ProfileViewModel`, `EditProfileViewModel`, `ProgressViewModel`,
  `NotificationsViewModel`, `SettingsViewModel`, `ChangePasswordViewModel`, `PhotoCropViewModel`, `HistoryViewModel`,
  `MistakesViewModel`; pure helpers `ActivityCalendar` and `WeeklyGoal` (`ActivityGoalModels.swift`).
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
  Practice and Rooms save a finished game with `ProfileService().save(result, for: uid)`; the Profile stats,
  history, progress and Home streak update straight away (Firestore snapshot listeners wrapped in `AsyncThrowingStream`).
- **Cloudinary** — profile pictures only (the brief allows Cloudinary for media). The photo is cropped to
  512 × 512 on the phone and uploaded with **one `URLSession` request** to an *unsigned* upload preset, so there is
  **no extra library** and **no API secret in the app**; only the picture's web address is stored in Firestore.
  Small versions are requested with Cloudinary's URL options (`c_fill,g_face,w_…`).
- **On the device (UserDefaults / `@AppStorage`)** — app language, reminder on/off and time, weekly goal. The widget's copy of the streak and
  today's category lives in the App Group's UserDefaults and is cleared on log out.

### Tests

`PolyQuizTests/` uses Swift Testing (83 tests): email / password validation, Sign Up and Change Password rules,
profile stats, streaks and badges, All Games filters and month groups, My Progress bars and categories, notification
filter and read-all, daily streak and category, photo crop maths, Cloudinary image addresses, the share image, and
Edit Profile (fake uploader, discard check), reminder planning, public profile stats and the widget's day rollover, mistakes (fixed / repeated), the activity
calendar grid, weekly goal counting and the private stats version — no network needed.

### Known limits

- Deleting an account removes its Firestore data and login, but not its Cloudinary picture (that needs the
  API secret, which the app must not contain).
- The Arabic language choice is saved but the translation is not added yet.
- Practice, Rooms and Ranks tabs show placeholders until their owners' screens are merged.
- The widget uses an App Group. The simulator needs nothing extra; on a real iPhone the signing team must have the
  App Group `group.Polytechnic.PolyQuiz` (Signing & Capabilities in Xcode).
- `publicStats` is updated when the player opens the app, so another player sees the numbers from that player's last visit.
