# LiftRyt — Architecture

This document describes what exists after each phase. It will grow with
every phase; decisions are logged at the bottom so later phases don't lose
the reasoning behind them.

## Monorepo

```
gymist/            # repo root folder name — predates the LiftRyt rebrand, kept as-is
├── apps/
│   ├── mobile/     # Flutter app
│   └── backend/    # FastAPI app
├── docs/
├── docker-compose.yml
└── README.md
```

One repo, not two. A recruiter or reviewer gets one clone and one commit
history where a feature (an API endpoint + the screen that calls it) lands
as a single, reviewable change instead of two out-of-sync repos. This only
stops paying off if mobile and backend ever need independent release trains
or separate teams — neither applies here.

## Backend — Clean Architecture layers

```
Route (app/api)  →  Service (app/services)  →  Repository (app/repositories)  →  Model (app/models)
      ↑                                                                              │
   Schema (app/schemas, Pydantic I/O contracts)                              SQLAlchemy + Postgres
```

- **`app/api/`** — versioned routers (`v1/`) plus an unversioned `/health`
  infra endpoint. Routes depend on services, never on the ORM directly.
- **`app/core/`** — cross-cutting config (`config.py`, pydantic-settings),
  logging, and the auth verification slot (`security.py`).
- **`app/db/`** — the async SQLAlchemy engine/session (`session.py`) and the
  declarative base (`base_class.py`, `base.py`) Alembic autogenerates against.
- **`app/repositories/`** — data access. `base_repository.py` is a generic
  async CRUD base every feature repository extends (get / get_multi /
  create / delete), so the first real repository (Phase 1's `UserRepository`)
  starts from proven code instead of a blank file.
- **`app/models/`, `app/schemas/`, `app/services/`** — empty in Phase 0,
  populated feature by feature. Models are SQLAlchemy ORM classes; schemas
  are the Pydantic request/response contracts; services hold business logic
  that doesn't belong in a route handler or a repository.

Every layer is async end-to-end (`asyncpg` driver, `async_sessionmaker`,
async Alembic migrations) — see the decision log for why.

## Mobile — Clean Architecture layers

```
presentation/  →  domain/  →  data/
(screens,         (entities,    (models, datasources,
 Riverpod           repository    repository impl —
 providers)         interfaces,   Hive local + Dio
                     usecases)     remote, offline-first)
```

`lib/features/<feature>/` is where this triad repeats per feature (see
`lib/features/README.md`). `lib/core/` holds everything cross-cutting so no
feature reinvents it:

- **`core/theme/`** — the design system: `app_spacing.dart` (8pt scale),
  `app_radius.dart`, `app_colors.dart` (a `ThemeExtension` with semantic
  tokens for both light and dark, plus a reserved `chartPalette` for the
  analytics phase), `app_typography.dart` (geometry-only type scale, Inter),
  `app_theme.dart` (assembles `ThemeData.light`/`.dark`).
- **`core/error/`** — `failures.dart` (sealed `Failure` hierarchy),
  `exceptions.dart` (data-source-level exceptions), `result.dart` (a
  hand-rolled `Result<T>` — `Ok`/`Err` — built on Dart 3 sealed classes and
  exhaustive `switch`, instead of pulling in `dartz`/`fpdart`). Data sources
  throw exceptions; repositories catch them and return `Result<T>`;
  presentation code never `try/catch`s — it exhausts the `Result`.
- **`core/network/`** — `dio_client.dart` builds the single app-wide `Dio`
  instance; `interceptors/error_interceptor.dart` normalizes every
  `DioException` into one of `core/error`'s own exception types so remote
  data sources never reason about Dio's internals; `network_info.dart`
  abstracts connectivity checks behind an interface so offline-first
  repositories are testable without a real network.
- **`core/storage/hive_service.dart`** — initializes Hive once at startup;
  feature phases register their `@HiveType` adapters and open their boxes
  here.
- **`core/di/core_providers.dart`** — Riverpod providers (codegen,
  `@riverpod`) for the shared `Dio` and `NetworkInfo` instances.
- **`core/router/app_router.dart`** — a single `go_router` `GoRouter`
  built with `StatefulShellRoute.indexedStack`, five branches (Dashboard,
  Log, Library, Insights, Profile) matching the eventual feature spec, plus
  a `redirect:` auth guard (Phase 1) gating the whole shell behind sign-in.
  Dashboard and Profile now render real screens (Phase 1, Phase 2); Log,
  Library, and Insights still render the shared `PlaceholderScreen` —
  swapping one in is a one-line change, not a restructure.
- **`core/widgets/`** — `app_scaffold.dart` (the bottom-nav shell),
  `placeholder_screen.dart` (the honest "not built yet" screen — one
  reusable widget, not five fake ones), `liftryt_logo.dart` (the wordmark).

### Offline-first shape (for when a feature lands)

A feature's `data/repositories/<feature>_repository_impl.dart` implements
its `domain` repository interface by: checking `NetworkInfo.isConnected`,
fetching from the Dio remote data source and writing the result into the
Hive local data source when online, and reading straight from the Hive
local data source when offline. The domain and presentation layers never
know which path was taken — they only see a `Result<T>`.

## Phase 1 — Authentication

Google Sign-In end to end: backend verification, mobile sign-in flow, route
guarding, persistent login, logout, and automatic profile creation. Built
and verified without a real Firebase project (see the decision log) — the
one thing that still needs the project owner is described below.

### Backend

- **`app/models/user.py`** — the first ORM model: `firebase_uid` (unique,
  indexed — the external identity), `email` (unique, indexed), `display_name`,
  `avatar_url`, `created_at`/`updated_at`. Migration:
  `alembic/versions/a96d152e032f_add_users_table.py`.
- **`app/repositories/user_repository.py`** — extends `BaseRepository[User]`
  from Phase 0, adds `get_by_firebase_uid`.
- **`app/core/security.py`** — `get_current_user`, a FastAPI dependency that
  verifies the `Authorization: Bearer <id_token>` header via the Firebase
  Admin SDK, then loads-or-creates the matching `User` row and keeps its
  `display_name`/`avatar_url` in sync with the Google identity on every
  call. The Firebase Admin app is initialized **lazily**, on first use, not
  at import time — so every Phase 0 endpoint (and the whole test suite)
  keeps working with zero Firebase configuration present. Hitting a
  protected route with no service account configured returns `503`
  (verified for real against a running server, not just mocked); hitting it
  with a bad token returns `401`.
- **`GET /api/v1/auth/me`** (`app/api/v1/routes/auth.py`) — the one endpoint
  Phase 1 adds. It **is** the "automatic profile creation" feature: the
  mobile app calls it right after Google Sign-In succeeds, and the first
  call creates the row.
- **Tests** (`tests/test_auth.py`) now run against a real **in-memory
  SQLite** database (`tests/conftest.py`'s `db_session` fixture,
  `sqlalchemy+aiosqlite`) rather than a stub session — real SQL, real unique
  constraints, still zero external services required for `pytest`. Only the
  Firebase token-verification boundary (`security._get_firebase_app`,
  `security.firebase_auth.verify_id_token`) is mocked; everything below that
  (user creation, the sync-on-repeat-login update, the repository) is
  exercised for real.

### Mobile

- **`lib/features/auth/`** — the first real feature, following the layering
  in `lib/features/README.md`, with one deliberate deviation: there's no
  `data/models/` Hive model, because Firebase Auth persists the session
  natively — there's nothing for this feature to cache locally. (There *is*
  a `data/models/user_profile_model.dart` — a plain Dio-response DTO for the
  backend-synced profile, not a Hive model.)
  - `domain/entities/app_user.dart` — the Firebase identity, independent of
    the `firebase_auth` package so no layer above `data/` imports it.
  - `domain/repositories/auth_repository.dart` +
    `data/repositories/auth_repository_impl.dart` — maps
    `GoogleSignInException`/`FirebaseAuthException` to `Failure`s; a
    cancelled sign-in (user dismisses the account picker) maps to
    `AuthCancelledFailure` (added to `core/error/failures.dart`) so the UI
    stays silent instead of showing an error banner for a non-error.
  - `domain/usecases/sign_in_with_google_usecase.dart`,
    `sign_out_usecase.dart`.
  - `presentation/providers/auth_providers.dart` — `authStateProvider`
    (the single source of truth the router and every screen watch),
    `meProvider` (fetches/re-fetches the backend profile whenever auth state
    changes), `SignInController` (drives the login button's loading/error
    state).
  - `presentation/screens/` — `SplashScreen` (shown only while auth state is
    resolving), `LoginScreen` ("Continue with Google"), `AccountScreen`
    (Phase 1's minimal scope for the Profile tab: identity + Logout only —
    the full Profile feature with avatar upload/units/theme/export is a
    later phase and will replace this screen).
- **`core/network/interceptors/auth_interceptor.dart`** — attaches the
  current Firebase ID token as a `Bearer` header on every request. Takes a
  `Future<String?> Function()` callback rather than importing `firebase_auth`
  directly, so `core/network` stays decoupled from the auth provider;
  `core/di/core_providers.dart` (`firebaseAuthProvider`, `googleSignInProvider`)
  is what wires the two together.
- **`core/router/app_router.dart`** — `redirect:` now watches
  `authStateProvider`: loading → `/splash`, signed out → `/login`, signed in
  → the tab shell (and out of `/splash`/`/login` if already signed in).
- **Test coverage**: `test/features/auth/data/repositories/auth_repository_impl_test.dart`
  (mocktail — success, cancel, and other-failure mapping) and
  `test/widget/app_shell_test.dart`, rewritten to override
  `authStateProvider` for both a signed-in run (shell + tab switching) and a
  signed-out run (redirected to `LoginScreen`) — no real Firebase call
  happens in either.

### Still required from the project owner

Nothing above needed a real Firebase project — but the sign-in flow cannot
actually complete end-to-end (on a device/emulator) until it exists.

**Dev-preview note (added when the project was first run end-to-end, after
Phase 6)**: `main.dart` swallows the exception `Firebase.initializeApp()`
throws when no config is present, mirroring the backend's lazy Firebase
Admin init — without this, the whole app failed to boot (a blank crash
before `runApp()`) instead of degrading, which made it impossible to even
visually check the shell/theme/routing without Firebase already
configured. `authStateProvider`, a `Stream`-returning provider, already
catches the resulting "no app" errors from every downstream Firebase call
and exposes them as `AsyncError`; the router already treats that as
signed-out. Net effect: the app now boots and shows the Login screen with
no Firebase project configured, and tapping "Sign in with Google" fails
cleanly (a real, visible error) instead of the entire app failing to
start. This is a permanent improvement, not a temporary hack — it stays
even once a real Firebase project exists, the same way the backend's
lazy init stays useful for any endpoint that doesn't need auth.

1. Create a Firebase project in the console, enable Google as a sign-in
   provider.
2. Download a service account key (Project settings → Service accounts →
   Generate new private key), save it as `apps/backend/firebase-service-account.json`
   (gitignored) or point `FIREBASE_SERVICE_ACCOUNT_PATH` at it.
3. Run `flutterfire configure` from `apps/mobile/` — generates
   `lib/firebase_options.dart`, `android/app/google-services.json`,
   `ios/Runner/GoogleService-Info.plist` (all gitignored already). This also
   typically applies the Google Services Gradle plugin to
   `android/app/build.gradle.kts`, which isn't applied yet (see decision
   log — applying it without the JSON file present breaks the Android
   build).
4. Once `firebase_options.dart` exists, switch `main.dart` from
   `Firebase.initializeApp()` to
   `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`
   (see decision log).

## Phase 2 — Dashboard

The Dashboard is a control center, not an analytics page: six cards, each
answering exactly one glanceable question, all backed by real repositories
and a real (currently mostly empty) database — no mock data, no fake
placeholders. Built while Firebase is still unconfigured, per the project
owner's direction to treat it as an infrastructure dependency to connect
later rather than a blocker.

### Backend

Two new, deliberately minimal models — the first slices of features that
get their own dedicated phases later:

- **`app/models/workout.py`** — `id`, `user_id`, `name`, `performed_at`.
  No exercise/set breakdown; that's the Workout Logger phase. Exists now so
  Dashboard's "today's workout", streak, and weekly-progress reads have a
  real table to query, without the Workout Logger phase having to retrofit
  the Dashboard endpoint later.
- **`app/models/weight_entry.py`** — `id`, `user_id`, `weight_kg` (canonical
  kg; unit display conversion is a Profile-phase concern), `logged_at`. The
  Weight Tracking phase adds goal weight, notes, history charts.
- **`app/services/dashboard_service.py`** — `build_dashboard()` aggregates
  both into a `DashboardResponse`: today's workout (a same-day query),
  streak (consecutive days with a workout, walking backward from today —
  today not having a workout *yet* doesn't break the streak), current
  weight (latest `WeightEntry`), a rolling 7-day `weekly_progress` window,
  and `recent_pr` — always `null`. A personal record needs per-exercise,
  per-set data that only exists once the Workout Logger + Exercise Library
  phases land; the schema (`RecentPr`) is fully defined now so the contract
  is stable and the mobile widget never has to change, but nothing
  populates it yet. This is an honest empty state, not a stub.
- **`GET /api/v1/dashboard`** — the one read endpoint. Verified against a
  live server (not just mocks): no token → `401`; a well-formed but
  unverifiable token with no Firebase configured → `503`; with the
  migration applied, a brand-new user gets a fully-populated-but-empty
  response (`streak_days: 0`, `today_workout: null`, all 7
  `weekly_progress` days `completed: false`).
- **`POST /api/v1/weight-entries`** — the one write endpoint this phase
  adds, and a deliberate scope decision: not the full Weight Tracking
  feature (history, goals, charts — still a later phase), just enough for
  Dashboard's "Current Weight" card and its Quick Actions "Track Weight"
  sheet to be genuinely functional rather than permanently empty.
- **Tests** (`test_dashboard.py`, `test_weight.py`) insert `Workout`/
  `WeightEntry` rows directly via the SQLite session — legitimate whitebox
  testing of the read/aggregation path ahead of the Workout Logger's own
  write endpoints existing. Cover: the honest empty state, today's-workout
  detection, streak counting *and* streak-reset-after-a-gap, latest-weight
  selection, and authentication requirements on both routes.

### Mobile

- **`lib/features/dashboard/`** — first feature to actually exercise the
  offline-first repository pattern Phase 0 built the plumbing for (Auth
  didn't need it; Firebase persists sessions natively).
  `data/repositories/dashboard_repository_impl.dart`: online → fetch, cache
  the raw JSON in Hive, return; online but the request fails → fall back to
  cache silently (a transient blip shouldn't blank a screen showing data
  the app already has); offline → serve cache directly, never touch the
  network; no cache in either failure case → `NetworkFailure`. Cached as a
  raw `Map<String, dynamic>` in a single `HiveBoxes.cache` box (via
  `DashboardSummaryModel.toJson()`/`.fromJson()`), not a generated Hive
  adapter — one aggregated, infrequently-changing response doesn't justify
  the codegen.
- **`lib/features/weight/`** — the real home the future Weight Tracking
  phase extends, not a throwaway one-off. `WeightRepository.logWeight` is
  **online-only** and returns `NetworkFailure` immediately if offline — the
  spec calls for offline weight logging eventually, but a real offline
  write queue (retry-on-reconnect, conflict handling) for one quick action
  is scope the Weight Tracking phase owns; shipping a half-built queue here
  would risk silently losing a user's entry, which is worse than an honest
  "you're offline" message.
- **`presentation/widgets/`** — one card per Dashboard requirement, all
  sharing `DashboardSectionCard` (one border/radius/padding recipe, so the
  screen reads as one system rather than six differently-styled widgets —
  Gestalt's common-region principle). Every card has an explicit empty
  state written as an invitation ("No workout logged yet", "Log a workout
  to start one"), not a blank space or an error.
- **`presentation/screens/dashboard_screen.dart`** — one `dashboardProvider`
  fetch drives the whole screen through a single `AsyncValue.when`
  (loading/error/data), not six independently-loading cards. See the UX
  decision log below for why.
- **Test coverage**: `dashboard_repository_impl_test.dart` (mocktail — all
  four online/offline × cache-hit/cache-miss combinations),
  `dashboard_screen_test.dart` (loading spinner, error+retry, and a fully
  populated screen — each via a direct `dashboardProvider` override, no
  network or Firebase involved), and `test/widget/app_shell_test.dart`
  updated so the signed-in case asserts against the Dashboard's real empty
  state instead of the retired placeholder.

### UX / HCI decisions

- **One loading state, not six.** The Dashboard is one API call, so it gets
  one `AsyncValue` and one loading spinner — six cards popping in
  independently at slightly different times would read as busy and
  unfinished, working against "calm, premium, uncluttered." Nielsen's
  "visibility of system status" is satisfied by a single, unambiguous
  signal instead of a flurry of them.
- **Quick Actions: exactly three, icon + label, ~80dp tall tiles.** Hick's
  Law — three is the number the spec asked for, and no more; adding a
  fourth would slow down the "what do I do right now" decision the row
  exists to answer. Tiles, not compact buttons, so the tap target is
  comfortably above the 48dp minimum without deliberately measuring it
  (Fitts's Law) and so recognition (icon *and* label) beats recalling what
  an icon-only button means.
- **Weekly Progress: 7 dots, no invented goal number.** Miller's Law's 7±2
  chunk maps exactly onto "the last 7 days," scannable at a glance. There's
  no user-configurable weekly goal yet (that's a Profile-phase concept), so
  the card reports what's real — days completed out of 7 — rather than
  fabricating a target to compare against.
- **Empty states are invitations, not dead ends.** "No workout logged
  today," "Not logged yet" are both tappable and lead somewhere real (the
  Log tab, the weight sheet) — progressive disclosure: the Dashboard shows
  the minimum needed to decide the next action, not a wall of zeros.
- **Today's Workout and Current Weight are tappable; Streak, Weekly
  Progress, and Recent PR are not.** The first two have an obvious next
  action (go log something); the latter three are purely informational —
  making them tappable with nowhere real to go would be a false affordance
  (Nielsen: don't promise interactions the system can't deliver).
- **Header replaces a generic `AppBar`.** A time-of-day greeting + today's
  date instead of an "Dashboard" title bar — the bottom nav already labels
  the tab, so a second label is redundant chrome; the greeting is
  information the header can only-so subtly earn its place with. Aligns
  with the visual-restraint principle from Phase 0 (no unnecessary chrome).
- **Animation: a single ≤200ms crossfade between loading/error/data, and
  0ms if the OS's reduce-motion setting is on** (checked via
  `MediaQuery.disableAnimations`). Nothing else animates — consistent with
  "subtle and purposeful," and respects an accessibility setting rather
  than overriding it.
- **Semantics on every card.** Screen-reader labels are written as the
  *meaning* ("Today's workout: Push Day. Tap to open.", "Monday, today: no
  workout") rather than describing the visual (icon shape, color) — WCAG's
  info-and-relationships principle, and it independently forces every card
  to have an unambiguous single purpose, which the visual design was
  already aiming for.

## Phase 3 — Workout Logger

Built as the product, not a feature: every screen exists to get a set
logged in as few taps as possible, one-handed, mid-workout, offline-proof.
The in-progress session lives entirely in Hive (zero network calls until
Finish) and a separate pending-sync queue guarantees a finished workout is
never lost even if the sync call itself fails.

### Backend

- **`app/models/exercise.py`** — deliberately minimal: `id`, `name`
  (unique, indexed), `primary_muscle` (indexed). Not the full future
  Exercise Library (custom exercises, equipment, admin panel) — just enough
  to log against and search by muscle group.
- **`app/models/workout_exercise.py`**, **`app/models/workout_set.py`** —
  the breakdown `app/models/workout.py` (Phase 2's minimal version) was
  always missing: a workout now has ordered exercises, each with ordered
  sets (`weight_kg`, `reps`). `Workout` gains `completed_at` (indexed,
  nullable — null means still in progress server-side) and `notes`.
  Cascade deletes flow workout → exercises → sets, so deleting a workout
  never leaves orphaned rows.
- **`app/services/workout_service.py`** — the phase's business logic:
  - `estimate_one_rm(weight_kg, reps)` — Epley formula
    (`weight_kg * (1 + reps / 30.0)`), reduces to `weight_kg` at 1 rep.
  - `create_workout()` / `update_workout()` — nested insert/replace via ORM
    relationships (`update` uses full-replace semantics: clear then
    re-append, simpler and safer than diffing).
  - `_build_completion_summary()` — only runs when `completed_at` is set;
    computes duration, total volume, volume delta vs. the last workout with
    the same name (`get_latest_by_name(exclude_id=...)`), and personal
    records by comparing each exercise's best set's estimated 1RM against
    `best_one_rm_before()` (the best 1RM for that exercise across all of
    the user's *prior* workouts).
- **`app/services/dashboard_service.py`** — Phase 2 left `recent_pr` always
  `null` with the contract already defined. `_find_recent_pr()` now
  actually populates it: scans recent workouts newest-first, reusing
  `workout_service`'s 1RM/best-before helpers to find the most recent set
  that was a genuine new PR.
- **`GET /api/v1/exercises?search=&muscle=`**, and the six
  `/api/v1/workouts` routes (create, list, get-latest-by-name, get-detail,
  update, delete) — all in `app/api/v1/routes/`.
- **Migrations**: a schema migration (exercises, workout_exercises,
  workout_sets tables; `workouts.completed_at`/`notes` columns) and a data
  migration seeding 41 real exercises across 7 muscle groups (Chest, Back,
  Shoulders, Legs, Biceps, Triceps, Core) via `op.bulk_insert` — applied
  and verified against the live Docker/Postgres stack.
- **Tests**: 13 new tests (`test_workouts.py`) plus `test_exercises.py` and
  a dashboard test proving a real PR now surfaces — **29/29 backend tests
  passing**, plus a full Docker Compose round-trip (migrations applied,
  curl-verified auth/validation boundaries against the live server).

### Mobile

- **`HiveBoxes.activeWorkout`** — a dedicated box, separate from the
  general `cache` box, because this is real user data that must never be
  evicted. This box *is* the app's "Auto Save."
- **`core/widgets/section_card.dart`** — Phase 2's
  `DashboardSectionCard` generalized and moved to `core/`, now shared by
  the Dashboard and the workout-history list. One shell, reused, not
  duplicated.
- **`lib/features/exercises/`** — a minimal read-only slice (search by
  name/muscle). `ExerciseRepositoryImpl` fetches the full list once,
  caches it in Hive, and filters client-side on every subsequent search —
  instant results per keystroke, works offline once fetched, no per-
  keystroke network round trip. The 41-exercise seed makes this a
  reasonable trade-off; it would not scale to a large user-generated
  library.
- **`lib/features/workout/`** — the phase's core:
  - **`ActiveWorkoutSession`** (domain entity) — the in-progress workout,
    held in memory and mirrored to Hive on every mutation.
    `.fromWorkoutDetail(asNewWorkout:)` powers prefill, edit, *and*
    duplicate from one factory; prefilled sets always start uncompleted
    (even copying exact past values) so the user confirms or adjusts each
    one rather than blindly re-logging.
  - **`ActiveWorkoutRepository`** (local-only, Hive) vs.
    **`WorkoutRepository`** (remote, Dio) — a deliberate split. The active
    session never touches the network; only `finish()`/`update()` do.
  - **`PendingWorkoutRepository`** — a lightweight, best-effort sync queue.
    If finishing fails (offline, or a transient server error), the session
    is queued here instead of lost; `SyncPendingWorkoutsUseCase` retries
    the queue once, opportunistically, the next time
    `ActiveWorkout.build()` runs (typically: opening the Log tab). Not a
    connectivity-listener-driven background sync system — the data is
    never at risk either way, since it stays queued until it succeeds.
  - **`FinishWorkoutUseCase`** — never throws. It strips the session down
    to completed sets/exercises, computes a local-only result immediately,
    clears the active session unconditionally, then attempts to sync; the
    result is server-enriched (PRs, volume delta) on success, or the
    local-only fallback (with `isSynced: false`) if offline or sync fails.
    This is what lets the completion screen appear the instant "Finish" is
    tapped, regardless of connectivity.
  - **`ActiveWorkout`** — a `@Riverpod(keepAlive: true)` notifier holding
    the single source of truth for "is there a workout in progress."
    `setCompletion()` is the one method that matters most in practice: if
    the completed set was the last one in its exercise, it auto-appends a
    fresh set pre-filled with the same weight/reps — the common case (another
    set at the same weight) becomes one confirming tap, not re-entry.
  - **Screens**: `StartWorkoutScreen` (quick-start chips from recent workout
    names, capped at 5, plus a name field and swipe-to-delete-with-undo
    history list), `ActiveWorkoutScreen` (live summary bar + exercise
    cards + Add Exercise + Finish/Save), `ExercisePickerScreen` (search +
    muscle-group chips), `WorkoutCompletionScreen` (the celebration
    screen), `WorkoutDetailScreen` (read-only past-workout view with
    Edit/Duplicate).
  - **Widgets**: `LiveSummaryBar` (Duration/Exercises/Sets/Volume,
    read-only, updates every second via an `autoDispose` ticking stream),
    `SetRow` (always-editable inline weight/reps fields + a 44dp circular
    complete button with haptic feedback), `ExerciseLogCard`.
- **Router**: `RoutePaths.log` now builds the real `LogTabScreen`
  (`session == null ? StartWorkoutScreen : ActiveWorkoutScreen`) instead of
  the Phase 0 placeholder.
- **Test coverage** (10 new tests, **26/26 mobile tests passing** total):
  `finish_workout_usecase_test.dart` (drops uncompleted sets, server-summary
  vs. local-fallback across online/offline/sync-failure branches),
  `start_workout_usecase_test.dart` (prefill, blank fallback, opt-out), and
  `active_workout_screen_test.dart` — a screen-level test that overrides
  only `ActiveWorkout.build()` (seeding an in-progress session) and lets
  every real mutation method run, proving the full notifier → Hive-persist
  → UI-reactivity pipeline end to end rather than mocking the notifier
  itself.

### UX / HCI decisions

- **Auto-prefill the next set on completion.** The single biggest tap-count
  reduction in the whole logger: confirming a set pre-fills the next one at
  the same weight/reps, so a 3-set exercise at one weight is "confirm,
  confirm, confirm," not "enter, enter, enter."
- **The complete button is the largest target in the row (44dp, circular)**
  because it's the action taken after *every* set — Fitts's Law applied to
  the single highest-frequency tap on the screen, with `HapticFeedback
  .lightImpact()` for immediate, sweaty-hands-proof confirmation that
  doesn't depend on seeing the screen change.
- **Live summary bar is informational-only, pinned to the top; actions live
  at the bottom.** Matches one-handed thumb ergonomics — information
  belongs where it's glanced at, primary actions belong in the
  thumb-reachable lower two-thirds. It also updates with zero network
  latency since every value is computed from local state already in memory.
- **Discarding an in-progress session asks for confirmation; deleting a
  past workout uses an undo-snackbar instead.** These look inconsistent
  but aren't: re-logging a whole session by hand after an accidental
  discard is real, costly physical effort, so Nielsen's error-prevention
  argues for a confirm dialog. Deleting an already-saved workout is
  trivially reversible (undo, or just re-enter one row), so the
  lower-friction Gmail-style optimistic-delete pattern is the better
  default there. The asymmetry is the point.
- **The completion screen never has "nothing to show."** `FinishWorkoutUseCase`
  guarantees *some* result — server-enriched or local-only — so "Great
  Session 💪" always appears immediately on tapping Finish. If the workout
  hasn't synced yet, a small, honest line says so ("Saved on this device —
  it'll upload once you're back online") rather than pretending it's
  already safely on the server.
- **Quick-start chips capped at 5 (Hick's Law), Recent Workouts list
  uncapped below them.** The chips answer "start what I usually do" in one
  tap; the list is the fallback for anything less common, so it doesn't
  need the same restraint.
- **Exercise picker uses muscle-group chips, not a dropdown.** All 7
  options are visible and one-tap — recognition over recall — and pairs
  with a search field for the case where the user already knows the name.

## Phase 4 — Exercise Management

Reframed from the roadmap's "Exercise Library" into "Exercise Management" —
the foundation the rest of the app (custom exercises, favorites, and
eventually Exercise Intelligence) builds on, not a static reference list.
Built after a deliberate design review that changed several things from a
literal reading of the spec; each is explained below and was chosen because
it produces a better product, not because it was easier to build.

### Design decisions that diverge from the literal spec

- **"Categories" → Movement Type (Compound / Isolation), not
  Strength/Cardio/Mobility.** The Workout Logger only tracks weight × reps.
  A "Cardio" category would let someone filter into an exercise they have
  no way to log meaningfully — no duration/distance fields exist anywhere
  in the schema. Compound vs. Isolation is a real, independent, established
  fitness taxonomy that's useful today ("just compound lifts") without
  promising a capability the app doesn't have. If duration/distance-based
  logging is ever built, an `exercise_type` field can be added additively
  then, informed by whatever that feature actually needs — inventing it
  now would be speculative.
- **One `exercises` table, not two.** Custom exercises live alongside
  global ones, distinguished by a nullable `owner_user_id`. This means
  `workout_exercises.exercise_id` never has to know or care which kind it
  references, and every future analytics/Exercise Intelligence query
  treats them identically — no unions, no dual-schema joins.
- **"Admin-managed" = curated via data migration, not an admin UI.**
  There's no admin-role system anywhere in this app, and building one now
  for a single-owner project is speculative scope nobody asked for. Global
  exercises stay curated the way the original 41 were seeded in Phase 3 —
  this phase adds real, individually-verified equipment/movement-type
  metadata to them via a data migration, not a back-office screen.
- **"Recently used" = derived from logged workouts, not a separately
  tracked "viewed" list.** Zero extra writes, can't drift out of sync, and
  "what you actually trained" is a more useful signal than "what you
  tapped on once." Computed with one aggregation query
  (`ExerciseRepository.recent_for_user`), not a stored table.
- **Deleting a custom exercise archives it, never hard-deletes.** A hard
  delete would either orphan past workout history that references it
  (`workout_exercises.exercise_id` denormalizes nothing else about the
  exercise, so a deleted row would break every past display of it), or
  have to be blocked outright once it's been used — a dead-end UX. `is_
  archived` removes it from search/the picker while workout history stays
  intact. One boolean column, strictly better outcome than either
  alternative.
- **Equipment/movement-type filters live in the new Library tab only —
  not the in-workout picker.** Phase 3 established the picker is used
  one-handed, mid-set, fatigued. Two more filter-chip rows there fights
  that directly. The picker keeps search + muscle chips + a new "Recent"
  shortcut row (fastest path to "what I always do"); the Library tab is
  the dedicated, unhurried surface for thorough browsing, favoriting, and
  custom-exercise management.
- **Fixing a latent bug this phase exposes**: `AccountScreen`'s sign-out
  never cleared the Hive `cache`/`activeWorkout` boxes. Harmless when
  `cache` only held a dashboard summary; now that it holds another
  account's private custom exercises and favorites, a second Firebase
  account signing in on the same device would see the first account's
  data. Fixed via `HiveService.clearUserScopedData()`, called after a
  successful sign-out.

### Backend

- **`app/models/exercise.py`** — extended from Phase 3's minimal shape:
  `equipment`, `movement_type` (both plain `String` columns with a
  `CheckConstraint` against a fixed value list, not a native Postgres
  `ENUM` — extending the allowed set later is a one-line `ALTER
  ... ADD CONSTRAINT`, not a painful `ALTER TYPE`), `owner_user_id`
  (nullable FK to `users.id`, `CASCADE` on delete, matching the
  `Workout`/`WeightEntry` convention), `is_archived`, `created_at`.
  Uniqueness is scoped, not global: a composite `UniqueConstraint
  (owner_user_id, name)` covers per-user custom-name uniqueness, plus a
  **partial unique index** (`WHERE owner_user_id IS NULL`, built with both
  `postgresql_where` and `sqlite_where` so it's enforced identically in
  production and in the SQLite-backed test suite) covers global-name
  uniqueness — a custom exercise may freely share a name with a global one
  or another user's custom exercise; the mobile UI's "Yours" badge
  disambiguates.
- **`app/models/exercise_favorite.py`** — a pure many-to-many join
  (`user_id`, `exercise_id` composite PK, `created_at`), no payload beyond
  that.
- **`app/services/workout_service.exercise_stats()`** — the query backing
  the Exercise Detail screen's "your stats" section: times performed
  (counted as distinct *workouts*, not sets — set-counting would inflate
  the number and misrepresent it as sessions), last-performed date, and
  the best-ever set, reusing `estimate_one_rm`. Fully derived from
  `workout_sets`/`workout_exercises`/`workouts`, nothing stored — it can
  never drift out of sync with actual history, the same reasoning behind
  Phase 3's `best_one_rm_before`.
- **`app/repositories/exercise_repository.py`** — `search()` now takes
  `equipment`/`movement_type`/`favorites_only` alongside the existing
  `query`/`muscle`, restricted to `owner_user_id IS NULL OR owner_user_id
  == :user_id` and `is_archived IS FALSE`; every read path (`search`,
  `get_detail`, `recent_for_user`) joins `exercise_favorites` once via a
  shared `_favorite_join()` helper so `is_favorite` is always populated
  in one query, never a follow-up round trip. `create_custom`/
  `update_custom`/`archive` enforce ownership by construction (`get_owned`
  only ever returns a row where `owner_user_id == user_id`). Favorite
  add/remove use a check-then-write (not a dialect-specific `ON CONFLICT`
  upsert) so the same code path is correct under both Postgres (prod) and
  SQLite (tests) — a small, deliberate simplicity-over-cleverness
  trade-off given favoriting is low-contention, single-user-at-a-time
  data.
- **`app/api/v1/routes/exercises.py`** — extended to a full resource:
  `POST` (create custom → `409` on a name collision), `GET /{id}` (detail
  + stats, `404` if not visible), `PATCH`/`DELETE` (`404` for anything not
  owned by the caller — not `403`, so the response doesn't confirm another
  user's exercise even exists), `POST`/`DELETE /{id}/favorite`, and `GET
  /recent` (declared before `/{exercise_id}` so FastAPI's route matching
  doesn't treat "recent" as an id, mirroring Phase 3's `/workouts/latest`
  precedent).
- **Migrations**: `c7e4f18a92b3` (schema — new columns as nullable,
  `exercise_favorites` table, the scoped-uniqueness constraints) followed
  by `d18f6c40b7e2` (data — hand-assigned, individually verified equipment
  + movement type for all 41 Phase 3 exercises, e.g. "Bench Press" →
  Barbell/Compound, "Lateral Raise" → Dumbbell/Isolation, "Ab Wheel
  Rollout" → Bodyweight/Compound — not a bulk default — then tightens both
  columns to `NOT NULL` and adds their `CheckConstraint`s once populated).
  Verified against a live Postgres run: `equipment`/`movement_type`
  grouped counts sum to all 41 rows, zero nulls.
- **Tests** (`test_exercises.py`, rewritten): search filter combinations,
  full custom-exercise CRUD including the 409-on-duplicate-name and
  404-on-not-owned/not-visible boundaries, favoriting (including
  idempotent double-favorite), recent-exercises ordering, and — the most
  important one — archiving a custom exercise that's already been used in
  a workout: it disappears from search but the workout's detail view
  still shows its name correctly, proving the archive-not-delete decision
  actually preserves history. **46/46 backend tests passing**, plus a full
  Docker Compose round-trip (both migrations applied against live
  Postgres, backfilled data verified by direct query, live auth/validation
  boundary checks).

### Mobile

- **`lib/features/exercises/domain/entities/exercise_options.dart`** — the
  canonical muscle/equipment/movement-type value lists, one source of
  truth shared by the picker, the Library tab, and the create/edit sheet
  (previously only the picker had its own private copy).
- **`Exercise`** gains `equipment`, `movementType`, `isCustom`,
  `isFavorite`. **`ExerciseStats`/`ExerciseDetail`** (new) carry the
  Exercise Detail screen's derived stats.
- **`ExerciseRepositoryImpl`** keeps Phase 3's fetch-once-cache-and-
  filter-client-side pattern — still the right call at this scale (dozens
  of exercises per user, not thousands) and now genuinely faster than a
  per-keystroke server round trip would be for "fast search." What's new:
  a **relevance ranking** (exact match, then starts-with, then contains,
  then alphabetical) so searching "press" surfaces "Overhead Press" ahead
  of "Close-Grip Bench Press"; and every mutation (`createCustom`,
  `updateCustom`, `archiveCustom`, `setFavorite`) clears the cache on
  success so the next search reflects it — simpler and safer than trying
  to patch the cached list in place for four different mutation shapes.
- **`FavoriteStarButton`** — an optimistic toggle: flips instantly, syncs
  in the background, reverts silently on failure. No loading spinner,
  deliberately — favoriting should feel like a single instant tap, the
  same trade-off Phase 3's set-completion button made and for the same
  reason. Contrast with `SaveCustomExerciseController` (create/edit),
  which *does* show a loading state, because saving a form is a
  deliberate, waitable action a spinner correctly represents.
- **`CreateExerciseSheet`** — one form serves both create and edit
  (`existing` null vs. set), opened as a modal bottom sheet matching
  `LogWeightSheet`'s precedent rather than a pushed screen, since a
  four-field form doesn't need its own place in the navigation stack.
  Reachable from three places: the Library tab's FAB, the exercise
  picker's "can't find it?" fallback (prefills the name from whatever was
  already typed into search), and an existing custom exercise's Edit
  action.
- **`ExercisePickerScreen`** — unchanged in filter complexity (still just
  search + muscle chips) but gains a "Recent" shortcut row (shown only
  when no search/filter is active) and a persistent "Create a custom
  exercise" row at the bottom of results, so creating one is always one
  tap away without cluttering the default view.
- **`ExerciseLibraryScreen`** (new, replaces the Phase 0 Library
  placeholder) — search, muscle/equipment/movement-type filter rows, a
  Favorites toggle, and a FAB for creating a custom exercise. The
  deliberately more thorough sibling to the picker; see the design
  decision above for why the split exists.
- **`ExerciseDetailScreen`** (new) — metadata, a favorite toggle, and the
  "your stats" section (times performed / last performed / best set) —
  an honest, real preview of what full Exercise Intelligence will later
  expand into (trends, charts), built on the same derived data, with
  nothing invented ahead of time. Custom exercises get Edit/Remove in a
  popup menu (mirroring `WorkoutDetailScreen`'s Edit/Duplicate
  convention); global exercises are view-only.
- **`HiveService.clearUserScopedData()`** — clears both the `cache` and
  `activeWorkout` boxes, called from `AccountScreen`'s sign-out handler.
  See the design decision above.
- **Router**: `RoutePaths.library` now builds the real
  `ExerciseLibraryScreen` instead of the Phase 0 placeholder — Insights is
  the only branch still a placeholder.
- **Test coverage** (15 new tests, **41/41 mobile tests passing** total):
  `exercise_repository_impl_test.dart` (cache-once behavior, every filter
  axis, the relevance-ranking order, cache invalidation on all four
  mutations, 409→`ConflictFailure`/network-exception→`NetworkFailure`
  mapping) and `create_exercise_sheet_test.dart` (the Create button stays
  disabled until every field is chosen, a successful save calls the
  usecase with the right arguments and returns the created exercise, and
  a 409 conflict renders inline rather than a generic error).

## Phase 5 — Analytics & Exercise Intelligence

Analytics and Exercise Intelligence as one connected system, not two: a
new Insights tab (the account-wide analytics hub) and a deepened Exercise
Detail screen (the per-exercise "signature" experience) share a single
backend analytics engine and a single design language. Every chart traces
back to one of nine real questions (see the full pre-implementation
proposal reviewed and approved before this phase started); nothing else
was added. A full implementation proposal — architecture, API contracts,
UX rationale — was written and approved before any code here was written;
the decisions below are what that proposal committed to, plus what
changed once real code met real edge cases.

### Backend

- **`app/services/analytics_config.py`** (new) — every rolling-window
  size and insight-rule threshold, named and centralized, per explicit
  direction to keep these tunable in one place rather than scattered
  magic numbers. Rolling 4-/8-week windows, not calendar months or a
  user-facing date picker — a comparison made on the 3rd of a month
  against a calendar "this month" would look artificially collapsed;
  rolling windows sidestep that and reuse one time unit throughout.
- **`app/services/analytics_service.py`** (new) — the engine. One shared
  building block, `session_timeseries_for_exercise()` (every completed
  session for one exercise, chronological, one point per session not per
  set), backs everything else: `exercise_stats()` (moved here from
  `workout_service`, now built on the timeseries instead of running a
  near-duplicate query), `detect_insights()` (per-exercise strength-
  change/plateau/new-1RM sentences), `classify_movers()`,
  `build_muscle_balance()`, `recent_prs()`, and `build_story()` (the
  Insights headline synthesis). `build_insights_summary()` backs `GET
  /insights`; `build_exercise_intelligence()` backs the `intelligence`
  field of `GET /exercises/{id}` — two presentation surfaces, one
  computation layer. Nothing here is stored or pre-aggregated: at one
  user's own workout-history scale, indexed SQL aggregation on request is
  simpler and faster than a materialized cache that could drift.
- **Insight rules, each with a stated minimum sample size** (dropping the
  day-of-week "you perform better on Mondays" example from the original
  brief was approved specifically on this principle): strength-increased/
  decreased needs ≥3 sessions; plateaued needs ≥4 sessions across ≥3
  weeks *and* still-active training within the last 2 weeks (otherwise
  it's abandoned, not plateaued); new-estimated-1RM needs ≥2. The same
  frequency-drop rule (≥50% session-count drop vs. the prior 4 weeks)
  runs at both the per-exercise and per-muscle-group grain.
- **`recent_prs()` bug caught by its own test**: the first implementation
  reused `workout_service.best_one_rm_before()` (built for evaluating only
  the *just-finished* workout, where "every other workout" and "every
  prior workout" are the same set) to retroactively scan full history —
  which incorrectly judged an *older* workout against a *newer* one that
  hadn't happened yet at the time. Rewritten to walk each exercise's
  timeseries chronologically with a running best-so-far, which is both
  correct and reuses `session_timeseries_for_exercise()` instead of a
  bespoke query.
- **`app/models/exercise_note.py`** (new) — a personal annotation per
  (user, exercise), mirroring `ExerciseFavorite`'s shape and reasoning
  exactly. "Delete" (clearing a note) removes the row rather than storing
  an empty string — "no note" and "a note that's blank text" shouldn't be
  different states.
- **`app/schemas/analytics.py`** (new) — `InsightItem` (the shared
  type/message narrative unit), the Insights response schemas, and the
  per-exercise `ExerciseIntelligence`/`ProgressPoint` schemas (the latter
  live in `app/schemas/exercise.py`, importing `InsightItem` from here —
  a one-directional dependency, not circular).
- **`GET /api/v1/insights`** (new) — `has_enough_data: false` (fewer than
  2 completed workouts total) short-circuits every other field to empty,
  so the mobile app renders one honest empty state instead of charts
  built from a point or two.
- **`GET /api/v1/exercises/{id}`** (extended) — gains `notes` (always
  present, independent of performance history — a note can be written
  before the exercise is ever logged) and `intelligence` (`null` until
  performed at least once).
- **`PATCH /api/v1/exercises/{id}/notes`** (new) — works for any exercise
  visible to the user, global or custom, exactly like favoriting.
- **`app/services/dashboard_service.py`** — its own PR-scanning logic
  (`_find_recent_pr`) replaced with a call to the new
  `analytics_service.recent_prs(limit=1)`, removing a second, subtly
  different implementation of "was this a personal record."
- **Migration**: `e4a7b21c9f56` adds `exercise_notes` only — every other
  number in this phase is computed, not stored, so no other schema change
  was needed.
- **Tests**: `test_analytics_service.py` (each primitive, each insight
  rule tested at, just under, and just over its threshold — including the
  `recent_prs` chronological-ordering regression above), `test_insights.py`
  (the aggregate endpoint, auth boundary, empty-data path), and
  `test_exercises.py` extended for `intelligence` and the notes endpoints.
  **72/72 backend tests passing**, plus a full Docker Compose round-trip
  with the migration applied and live auth-boundary checks.

### Mobile

- **`lib/features/insights/`** (new feature module) — owns the Insights
  tab only: aggregate entities, repository (fetch-and-cache-with-offline-
  fallback, mirroring `DashboardRepositoryImpl` exactly), and the screen.
- **`features/exercises/` extended, not a second "Exercise Intelligence"
  feature** — the `intelligence` payload, progress timeline, and notes
  editing all live on the entity and screen Phase 4 already built. This
  is what "Exercise Intelligence grows out of Analytics" means in code,
  not only in navigation: one screen deepens, rather than two systems
  existing side by side.
- **`core/entities/insight_item.dart`** and **`core/widgets/insight_row.dart`**
  (new, promoted to `core/`) — the typed narrative sentence and its
  rendering are needed by both `features/insights` (the "story") and
  `features/exercises` (the intelligence strip); living in `core/` avoids
  either feature depending on the other for a two-field shared type.
- **`fl_chart` added** (its reserved-since-Phase-0 moment) for exactly
  three charts: two weekly bar charts (Consistency, Volume — deliberately
  the same visual shape, so scrolling between them reads as one language,
  not two — Jakob's Law) and one progress-timeline line chart on Exercise
  Detail. No chart anywhere plots two series on one scale (the classic
  dual-axis mistake); Exercise Detail's 1RM-vs-volume choice is a
  segmented toggle switching which single series renders, not two lines
  sharing an axis.
- **`CollapsibleSection`** (new) — the Insights tab's progressive-
  disclosure shell: a collapsed summary row (plus an optional delta
  badge) is the default state for every section below the always-visible
  "story" card; the chart or list only builds once the user taps to
  expand. **A real bug this surfaced and fixed**: `ExpansionTile`'s
  `ListTile` painted inside a directly-decorated `Container` loses its
  ink-splash/highlight rendering (Flutter's own "ListTile background
  color or ink splashes may be invisible" assertion) — caught by the
  widget test that actually taps a section open, not by `flutter analyze`
  or a visual glance. Fixed by inserting a `Material(type: transparency)`
  between the decorated container and the tile.
- **`ExerciseRepositoryImpl.getDetail()`** extended to cache-and-fall-back
  like every other read-heavy screen (Phase 4 left it online-only). A
  genuine `404` (exercise archived or deleted) still surfaces immediately
  rather than silently falling back to a stale cache — only connectivity-
  shaped failures (offline, timeout, a transient 5xx) trigger the
  fallback.
- **`updateNotes()` architected for an offline queue that doesn't exist
  yet** — the write is online-only today (matching Phase 2's weight-
  logging precedent: a low-frequency, non-blocking action isn't worth a
  write-queue at this usage rate), but it's reached through the same
  single `ExerciseRepository.updateNotes()` interface method every other
  write uses. Adding queuing later is entirely an `ExerciseRepositoryImpl`
  -internal change — no interface, usecase, or UI change required.
- **`FavoriteStarButton`-style optimistic UI was *not* used for notes** —
  a note edit shows a small loading indicator and a real error state
  (`SaveNotesController`) instead of instant-then-maybe-revert, because
  unlike a one-tap favorite toggle, a note is free-text the user just
  typed; silently reverting typed text on failure is a worse experience
  than a visible "couldn't save, check your connection."
- **Test-viewport scrolling lesson** (documented for future widget
  tests): a plain `ListView(children: [...])` is still Sliver-backed, so
  a widget test's default 800×600 viewport only *builds* elements near
  the visible/cache region — `find.text()` on content further down a long
  screen (Exercise Detail's averages/sessions/notes, below the chart)
  returns nothing until the test scrolls there via
  `tester.scrollUntilVisible()`. Not lazy in the `ListView.builder` sense,
  but lazy enough to matter for element-tree finders.

### UX / HCI decisions

- **The Insights tab tells a story, not a report.** A headline "story"
  card (3–5 synthesized sentences: what improved, what deserves
  attention) is always visible at the top; every supporting chart is
  collapsed by default. This is progressive disclosure applied to an
  entire screen, not just one widget — the user gets the takeaway in one
  glance and drills into evidence only if they want it.
- **Every row that names an exercise is tappable, straight into that
  exercise's Detail screen.** An insight with no next step is trivia, not
  intelligence (Nielsen: match between system and the real world) — this
  is also the literal mechanism behind "Insights → Exercise → Exercise
  Intelligence," not just a navigation label.
- **Ranked bars, never a pie chart, for Muscle Balance.** Bar length is
  judged more accurately than angle or area — a real perceptual-accuracy
  reason, not a stylistic one.
- **Insight sentences are observational, never prescriptive.** "Chest
  training frequency has dropped 40%" rather than "you should train chest
  more" — the tap-through to Exercise Library/Detail *is* the "what to do
  next" answer; a workout logger presuming to give training advice would
  overreach the honest, descriptive tone the rest of the product commits
  to.
- **Minimum-sample gating before any insight speaks, everywhere.**
  Applied uniformly from the per-exercise rules down to the whole-tab
  empty state — a confident, statistically thin claim costs more trust
  than a quiet "not enough history yet," the same principle that ruled
  out the day-of-week insight entirely.

## Phase 6 — Weight Tracking (full)

Phase 2 shipped a deliberately minimal slice: a quick-log sheet, no
history, no goals, no chart (documented then as an explicit deferral).
This phase builds the rest — a dedicated Weight screen with an editable
history, a smoothed trend chart, and an optional goal weight — without a
separate written proposal, per standing direction to move straight to
implementation on routine phases and only raise a proposal for a genuine
architectural fork. No fork surfaced here: every pattern (fetch-cache-
fallback repository, online-only mutations behind a stable interface,
`fl_chart` trend line, swipe-to-delete-with-undo) already exists elsewhere
in the app and is reused, not reinvented.

### Backend

- **`app/models/weight_goal.py`** (new) — one row per user
  (`user_id` primary key), mirroring `ExerciseNote`'s "no row means unset"
  shape rather than a nullable column on `User`: a goal weight is a
  weight-tracking concept, not an auth/profile one, so it doesn't belong
  on the `User` model even though it's logically 1:1.
- **`app/services/weight_service.py`** (new) — `build_weight_summary()`
  is the one aggregate the mobile screen calls: raw entries (for the
  list), a smoothed trend line (for the chart), and the goal-progress
  numbers, mirroring how `analytics_service.py` backs Insights with one
  computed payload per screen. Same-day duplicate readings are averaged
  into one daily value first (`_daily_averages`), then a trailing
  `TREND_SMOOTHING_WINDOW = 7` moving average over those daily values
  produces the trend line — body weight fluctuates day to day from water/
  food, so a raw connect-the-dots line would read as noise; a moving
  average is the standard, well-understood technique real weight-tracking
  apps use, not an invented metric. The window is a trailing count of
  *measurements*, not a strict calendar week, since not everyone logs
  daily.
- **`GET /api/v1/weight-entries`** (repurposed — was create-only) — now
  also the summary read, returning `WeightSummary` (entries, trend,
  current/starting weight, `change_kg`, goal, `remaining_to_goal_kg`).
  `PATCH /{entry_id}` and `DELETE /{entry_id}` (new) let a mistaken or
  backdated entry be corrected instead of only ever appended-to.
  `PATCH /weight-entries/goal` (new) sets or clears (`null`) the goal —
  registered before the `/{entry_id}` route so the literal `/goal` path
  is matched first, not swallowed by the `int` path parameter.
- **Migration**: `8df56258e7ea` adds `weight_goals` only — every trend/
  average number is computed on request from `weight_entries`, matching
  Phase 5's "don't materialize what a fast query can compute" precedent.
- **Tests**: `test_weight_service.py` (daily averaging, smoothing over a
  trailing window, single-entry/no-change edge case, goal-progress math,
  clearing a goal) and `test_weight.py` extended (summary shape, edit,
  delete, cross-user 404 isolation, goal set/clear). **87/87 backend
  tests passing**, plus a full Docker Compose round-trip with the
  migration applied and live auth-boundary checks.

### Mobile

- **`features/weight/` extended, not rebuilt** — Phase 2's entities,
  datasources, and repository gain the new operations (`getSummary`,
  `updateEntry`, `deleteEntry`, `setGoal`) alongside the existing
  `logWeight`, following the same one-usecase-per-repository-method
  convention `features/exercises` established.
- **`WeightRepositoryImpl.getSummary()`** uses the fetch-cache-fallback
  pattern (mirrors `InsightsRepositoryImpl` exactly) so weight history
  stays visible offline; the four mutations stay online-only behind a
  shared `_guardOnline<T>()` helper (a small simplification of the
  Phase 2 inline try/catch, now written once instead of duplicated per
  method).
- **`ProgressTimelineChart` promoted from `features/exercises/` to
  `core/widgets/`** — Weight History's trend chart is the same shape
  (single-series line, area fill, emphasized latest point, tap tooltip)
  Exercise Detail already built; promoting it avoids either feature
  depending on the other, matching the `InsightItem`/`InsightRow`
  precedent from Phase 5. It gained one optional addition: `goalValue`
  renders a muted dashed horizontal reference line, used here for the
  weight goal and unused (`null`) by Exercise Detail's call site.
- **`LogWeightSheet` extended for edit**, not duplicated — an optional
  `existing` parameter (`CreateExerciseSheet`'s exact create/edit shape)
  plus an optional date picker (defaults to "Today," one tap away)
  unlocks both editing a past entry and backdating a forgotten one,
  without adding friction to the zero-tap-beyond-the-number fast path
  the Dashboard's Quick Action still uses.
- **`WeightHistoryScreen`** (new) — header stats (current weight, a
  change badge, goal progress), the trend chart, and a swipe-to-delete-
  with-undo history list, reusing `StartWorkoutScreen`'s exact
  `Dismissible` + `Timer` + `SnackBarAction('Undo')` pattern rather than
  inventing a second delete idiom.
- **Dashboard's Current Weight card re-targeted**: previously its tap and
  the Quick Actions "Track Weight" button did the identical thing (open
  the log sheet) — a real redundancy now that there's somewhere more
  useful to go. The card now opens `WeightHistoryScreen` once data
  exists (an informational card's tap becomes "show me more," matching
  "Today's Workout"'s and "Recent PR"'s existing behavior), falling back
  to the log sheet directly only when nothing has been logged yet, so a
  brand-new user's very first action stays one tap.

### UX / HCI decisions

- **Weight change is never colored red.** A single reading moving the
  "wrong" way isn't a failure worth flagging in alarm color on a body-
  weight screen — the change badge is only ever success-green (moving
  toward a set goal) or neutral gray, never `colors.error`. Body weight
  is sensitive; the UI shouldn't editorialize a number that fluctuates
  naturally.
- **No color-coded change without a stated goal.** Without a goal, "is
  a weight increase good or bad" is unknowable — LiftRyt doesn't ask
  whether a user is bulking or cutting, so an ungoaled change is shown
  as plain fact, not evaluated.
- **The date field is a tap away, not a required step.** Keeping "Today"
  as the zero-interaction default preserves the fast daily-log path
  Phase 2 built (Hick's Law: no extra decision for the common case),
  while still making backdating possible for the person who forgot
  yesterday.
- **Delete lives only on the swipe gesture, not inside the edit sheet.**
  One place for a destructive action, matching the Recent Workouts list's
  existing pattern — putting a delete button next to a save button in the
  same form invites mis-taps on a screen used one-handed.

## Phase 7 — Profile (full)

Phase 1 left `AccountScreen` as an honest stand-in: identity plus Logout,
explicitly documented as "will be replaced by the full Profile feature."
This phase replaces it with the user's personal control center — avatar
upload, theme, units, data export, and account deletion — extending
`features/auth` rather than creating a new top-level feature, since every
new capability is fundamentally about the same `User`/`UserProfile`
entity that feature already owns. No separate proposal was written for
this phase (per standing direction); the one fork worth recording is
below.

### Backend

- **`User` model** gains `avatar_override_path` (nullable, a custom
  upload) and `unit_preference` (`'kg'`/`'lb'`, `CheckConstraint`-
  enforced, defaults `'kg'`). `avatar_url` (the Google-synced column) is
  untouched — a computed `effective_avatar_url` property prefers the
  override, falling back to the Google photo, so a custom upload is never
  silently overwritten by the next Google sync.
- **`app/api/v1/routes/users.py`** (new router, prefix `/users`) —
  `PATCH /me/preferences`, `POST`/`DELETE /me/avatar`, `GET /me/export`,
  `DELETE /me`. `GET /api/v1/auth/me` is unchanged in shape (still the
  session-bootstrap read); the new mutation surface deliberately lives in
  its own router rather than growing `auth.py`, since "manage my profile"
  and "establish my session" are different concerns.
- **Avatar storage**: uploaded files are validated (JPEG/PNG/WebP,
  ≤5MB), written to `{uploads_dir}/avatars/{user_id}.{ext}`, and served
  via a `StaticFiles` mount at `/uploads`. `settings.uploads_dir`
  (default `"uploads"`) is overridable — tests point it at a throwaway
  `tmp_path` rather than writing real files into the repo checkout. A
  Docker named volume (`backend_uploads`) keeps uploads across container
  restarts, matching `pgdata`'s pattern.
- **`app/services/export_service.py`** (new) — assembles the full data
  export (workouts with sets, weight entries, goal, custom exercises,
  notes) as a plain nested `dict`, not a Pydantic model: the shape
  mirrors the ORM graph closely enough that a schema would just restate
  it, and this is a write-once, human-readable export file, not an API
  contract another client depends on.
- **Delete account**: deletes the local `User` row first (every other
  table cascades via its existing `ondelete="CASCADE"` FK — no new
  cleanup code needed), then best-effort deletes the Firebase user,
  swallowing that failure. This order means a Firebase-side error never
  leaves local data behind after the user was told it was gone; if the
  Firebase delete fails, the user simply gets a fresh local row
  auto-created on their next sign-in (self-healing, not a broken state).
- **Real bug found and fixed in the test infrastructure itself**: writing
  the delete-account test exposed that SQLite silently ignores every
  `ondelete="CASCADE"` unless `PRAGMA foreign_keys=ON` is set per
  connection — the whole test suite had been running against a database
  that never actually enforced any FK constraint it declared, while
  Postgres (used in every real Docker run) enforces them by default. Now
  set via an `event.listens_for(engine.sync_engine, "connect")` hook in
  `conftest.py`, applying to every test in the suite, not just this
  phase's — a latent gap in test fidelity closed as a side effect of a
  routine feature, not something anyone was hunting for.
- **Tests**: `test_users.py` (preferences, avatar upload validation and
  storage, avatar removal reverting to the Google photo, export contents,
  delete-account cascade verified via a re-created empty account, auth
  boundaries). **99/99 backend tests passing**, plus a full Docker
  Compose round-trip with the migration applied and live auth-boundary
  checks against the real endpoints.

### Mobile

- **`core/utils/weight_units.dart`** (new) — a `WeightUnit` enum
  (`kg`/`lb`) with `displayValue()`/`toKg()`/`format()`. This is the
  *only* place kg-to-lb math happens; storage and the API stay in
  kilograms everywhere, matching the backend's own canonical unit.
  Promoted to `core/` because every feature that shows a weight number
  (Dashboard, Weight, Workout, Exercises, Insights) needs it.
- **`unitPreferenceProvider`** (in `features/auth`, derived from `me`) —
  defaults to kg while `me` is loading, erroring, or the user is signed
  out, rather than introducing a third "unknown" state every call site
  would otherwise have to handle. This default paid off immediately:
  every existing widget test that never overrides `meProvider` kept
  passing unchanged, because the fallback silently matches the
  pre-Profile-phase behavior.
- **Units applied at every weight-number call site**: Dashboard
  (`CurrentWeightCard`, `RecentPrCard`), the whole Weight feature
  (`LogWeightSheet`, `SetGoalSheet`, `WeightHistoryScreen`'s header/chart/
  list), Workout's `SetRow` (the input itself — typed values convert to
  kg before saving, existing kg values convert to the display unit),
  Exercise Detail (personal best, averages, progress chart), and
  Insights (movers' e1RM, recent PRs, the volume chart). Each of these
  now watches `unitPreferenceProvider`; the underlying stored/synced
  numbers never change, only how they're displayed and typed.
- **`ProfileScreen`** (new, replaces `AccountScreen`) — four sections:
  identity + avatar (tap the edit badge to pick from the photo library or
  remove a custom photo), Preferences (theme `SegmentedButton`, units
  `SegmentedButton`), Your Data (export → OS share sheet via
  `share_plus`), and Account (sign out, delete account behind a
  confirmation dialog). Designed as a control center, not a settings
  list — each section's heading alone tells you what's in it
  (recognition over recall).
- **Theme switching**: `AppThemeMode` (new, `core/theme/`), a
  `keepAlive` notifier backed by a new Hive box (`HiveBoxes.settings`)
  that survives `clearUserScopedData()` on sign-out — deliberately, since
  theme is a device preference, not an account one (see the Fork below).
  `LiftRytApp` passes it straight to `MaterialApp.router`'s `themeMode`.
- **Test-viewport lesson, again**: `ensureVisible` (not
  `scrollUntilVisible`) turned out to be the correct tool for tapping
  "Delete account" — the last item in a plain `ListView`, already present
  in the element tree but pinned right at the bottom edge of the default
  800×600 test viewport. `scrollUntilVisible` is for content that doesn't
  exist in the tree yet (lazy lists); `ensureVisible` is for something
  that does and just needs scrolling fully into frame. Documented here
  since Phase 5 and Phase 6 both hit the *lazy* variant of this same
  class of gotcha, and this is the direct-visibility half of it.

### The one fork: units and theme, same phase, different storage

Both are "preferences," but they were deliberately split: **units live on
the backend** (`User.unit_preference`, synced account-wide across
devices), while **theme lives in local Hive** (device-only, survives
sign-out). The reasoning: a unit preference is about the *person* — "80kg"
and "176lb" describe the same body regardless of which phone they're
holding — so it belongs with their account. A theme preference is about
the *device and the moment* (screen, lighting, personal taste that can
differ phone-to-phone), and most apps that sync it account-wide get
complaints, not gratitude, for doing so. This is the closest thing to an
architectural fork this phase produced, and it's recorded here rather
than in a separate proposal since it's a single, bounded decision, not a
structural change to the app.

### UX / HCI decisions

- **`ProfileScreen` as a control center, not a settings list.** Four
  named sections (Preferences, Your Data, Account, plus the identity
  header) rather than one long flat list of rows — recognition over
  recall, and each section is independently scannable.
- **No fabricated privacy toggles.** "Privacy-focused settings" is
  satisfied through real transparency (data export) and real control
  (account deletion) — not invented switches for tracking/analytics
  systems that don't exist in this app. A toggle that does nothing real
  is worse than no toggle.
- **Avatar picker is gallery-only, not gallery-or-camera.** One picker
  entry point (fewer decisions, Hick's Law) covers the actual need — "set
  a photo of myself" — without the added permission surface and code path
  a camera option would add for marginal benefit.
- **Delete account behind a confirmation dialog, not a second screen or
  type-to-confirm.** The dialog's body states exactly what's lost
  (workouts, weight history, custom exercises) and that it can't be
  undone — enough friction for a destructive, irreversible action without
  over-engineering a typed-confirmation flow this app's stakes don't
  demand (contrast a financial or multi-user product, where they would).

## Phase 8 — Product Polish

A dedicated pass across the whole app, treated as its own phase rather
than cleanup folded into Phase 7. The prior seven phases already built
real empty/loading/error states, consistent spacing/typography tokens,
and offline-aware repositories as they went — so this phase's job was to
find the *inconsistencies* those incremental builds left behind, not to
retrofit basics that were already there. Concrete findings and fixes:

- **`ProfileScreen` was missing the `AnimatedSwitcher` fade every other
  top-level async screen (Dashboard, Insights, Weight History) uses
  between its loading/data/error states.** Built in Phase 7 without it;
  fixed to match, so switching from a spinner to content doesn't pop.
- **Charts had zero accessibility semantics.** `fl_chart` renders as an
  opaque canvas with no built-in screen-reader support — a VoiceOver/
  TalkBack user got literally nothing from `ProgressTimelineChart` or
  `WeeklyBarChart`, the two shared chart widgets used on five different
  screens. Both now wrap their canvas in `Semantics(image: true, label:
  ...)` with a one-sentence computed summary ("Chart from 82.0 kg to
  79.5 kg, down overall") and `ExcludeSemantics` around the canvas itself
  (whose per-pixel content has nothing meaningful to announce). This is a
  real accessibility gap closed for every chart in the app at once,
  fixed at the shared-widget level rather than per screen.
- **`WeightHistoryScreen`'s FAB had no tooltip; `ExerciseLibraryScreen`'s
  did.** Same control, same purpose ("add"), inconsistent labeling for
  screen-reader/long-press users. Both now say what they do ("Log
  weight" / "New exercise").
- **Reviewed and left unchanged, deliberately**: haptic feedback stays
  reserved for `SetRow`'s complete button — the single highest-frequency
  interaction in the app. Extending it to every tap (favorites, toggles)
  would dilute that signal rather than strengthen it. Exercise Library
  and Exercise Detail's `.when()` calls stay without `AnimatedSwitcher`
  — unlike Dashboard/Insights/Weight (which load once per visit), these
  screens re-filter live as the user types/interacts, where a fade on
  every keystroke would read as flicker, not polish.

## Phase 9 — Production Readiness Audit

A systematic review across architecture, security, performance,
accessibility, and testing — organized by what was checked, what was
found, and what was fixed versus documented as a known, deliberately
deferred limitation. Nothing here was fixed by guessing; each finding
below was verified against the actual code before being called a finding.

### Fixed

- **Avatar upload trusted a spoofable header.** `UploadFile.content_type`
  is supplied by the client and trivially forged — a request can label
  arbitrary bytes `image/png`. Validation now sniffs the actual file
  signature (`_detect_image_extension`, checking the real JPEG/PNG/WebP
  magic bytes) instead of trusting the claim, closing a real content-type
  confusion vector. A test proves the fix: a `<script>` payload labeled
  `image/png` is rejected with `415`, not accepted.
- **The test suite never actually verified cascade-delete behavior.**
  Found while building Phase 7's delete-account test: SQLite silently
  ignores every `ondelete="CASCADE"` FK unless `PRAGMA foreign_keys=ON`
  is set per connection, so the whole suite had been running against a
  database that didn't enforce any of the constraints it declared, while
  the real Postgres deployment enforces them by default. Fixed once in
  `conftest.py` (an `event.listens_for(engine.sync_engine, "connect")`
  hook), applying retroactively to every existing test, not just the new
  one — closing a latent gap in test fidelity that predates this phase.

### Reviewed, no issue found

- **Authorization/IDOR**: every route derives its subject from
  `current_user` (via `get_current_user`'s Firebase-token dependency);
  no route anywhere accepts a caller-supplied `user_id` that could be
  swapped to reach another account's data. Every entity-scoped mutation
  (weight entries, exercises, notes) additionally checks per-row
  ownership (`get_owned`) before acting.
- **Secrets/logging**: no hardcoded API keys or secrets in the mobile
  codebase; `LoggingInterceptor` only logs method/URL/status in debug
  builds, never headers or bodies, so a bearer token can't leak through
  app logs. No `debug=True` anywhere in the FastAPI app.
- **SQL injection / mass assignment**: 100% SQLAlchemy ORM with
  parameterized queries; every write goes through an explicit Pydantic
  schema naming its exact fields, never a blind `**request.dict()` into
  a model.
- **Path traversal on `/uploads`**: `avatar_override_path` is always
  server-generated from `current_user.id` (an integer), never from
  user-supplied text, so there's no user-controlled path component to
  exploit even before accounting for Starlette's own `StaticFiles`
  traversal protection.
- **Connection resilience**: `pool_pre_ping=True` already set on the
  async engine, so a dropped/stale Postgres connection is detected and
  replaced rather than surfacing as a request failure.

### Documented, deliberately deferred (not fixed this phase)

- **No rate limiting** on any endpoint (sign-in, avatar upload, exports).
  Real gap for a public launch; deferred because doing it properly
  (a shared store for distributed rate state, not an in-process counter
  that resets per instance) is real new infrastructure, not a
  code-review-sized fix. Flagged here rather than bolted on partially.
- **`cors_origins` is dev-only** (`localhost`, `10.0.2.2`). Must be set
  to the real app domain(s) before a public release — already
  externalized via `Settings`/env var, so this is a deploy-time
  configuration step, not a code change.
- **No connection-pool tuning** (`pool_size`/`max_overflow` left at
  SQLAlchemy defaults). Reasonable for current scale; revisit with real
  production traffic numbers rather than guessing at a multiplier now.
- **No automated CI pipeline** (`.github/workflows/ci.yml`) — the
  intended shape has been documented since Phase 0 (see below) but
  never built; every phase's `flutter analyze`/`test` and `ruff`/
  `black`/`pytest` runs have been manual so far.

## CI (not built yet)

A future `.github/workflows/ci.yml` runs, on every push/PR:
`flutter analyze && flutter test` for mobile, and
`ruff check . && black --check . && pytest` for the backend. Not created in
Phase 0 — noted here so the intended shape isn't lost.

## Decision log

| Decision | Choice | Why |
|---|---|---|
| SQLAlchemy mode | Async (`asyncpg`, async Alembic template) | Matches FastAPI's async-native design end-to-end; baked into every session/repository/route signature, so confirmed with the project owner before building on it. |
| Riverpod style | Codegen (`@riverpod`) | Less boilerplate for the `family`/`autoDispose` providers the analytics phase will need; costs a `build_runner` step on every provider change (acceptable trade-off, confirmed with the project owner). |
| Local storage | `hive_ce` / `hive_ce_flutter`, not `hive`/`hive_flutter` | The original `hive` package is effectively unmaintained; `hive_ce` is the actively maintained, API-compatible community fork. Confirmed with the project owner as a deviation from the literal package name. |
| `features/` scaffold | Bare folder + `README.md` explaining the layering convention, no reference feature | The project owner chose this over a fully-layered `_template` feature; the pattern gets proven for real when Phase 1 (Auth) builds the first feature. |
| Postgres host port | `5433`, not `5432`, in `docker-compose.yml` | Port `5432` was already bound by an unrelated local Postgres container on the dev machine; only the host-side mapping changed — the backend container still talks to `db:5432` on the internal Docker network. |
| Typeface | Inter, bundled locally as a variable font (`assets/fonts/Inter-Variable.ttf`, OFL-licensed) | The app is offline-first, so runtime font fetching (`google_fonts` package) would contradict that; bundling avoids any network dependency for typography. |
| Linting | `very_good_analysis` (Dart), `ruff` + `black` (Python) | Stricter than the defaults; `flutter analyze` and `ruff check` both pass with zero issues as of Phase 0. |
| Result type | Hand-rolled `Result<T>` (`core/error/result.dart`) | Dart 3 sealed classes + exhaustive `switch` give the same ergonomics as `Either` without a `dartz`/`fpdart` dependency. |
| Firebase Admin init | Lazy (`app/core/security._get_firebase_app`), not at import time | Keeps every non-auth endpoint (and the whole Phase 0 test suite) working with zero Firebase config present; a protected route returns a clear `503` instead of the whole API failing to boot. |
| Backend test DB | Real in-memory SQLite (`sqlite+aiosqlite`) via a per-test fixture, replacing Phase 0's stub session | Proves the repository/model layer for real (unique constraints, actual queries) while still needing zero external services for `pytest`. Only the Firebase verification boundary is mocked. |
| `google_sign_in` v7 API | `GoogleSignIn.instance.initialize()` + `.authenticate()`, not the old `GoogleSignIn().signIn()` | The dependency resolved to v7, which shipped a breaking rewrite (singleton instance, split authentication/authorization, `GoogleSignInException` instead of returning `null` on cancel). Verified against the installed package source, not assumed from older docs/examples. |
| Firebase init in `main.dart` | `Firebase.initializeApp()` (no explicit options), not `DefaultFirebaseOptions.currentPlatform` | `firebase_options.dart` doesn't exist until `flutterfire configure` runs against a real project (blocked on the project owner). The no-args form is a legitimate, documented Firebase Flutter API — it reads native config (`google-services.json`/`GoogleService-Info.plist`) instead — and keeps the entire app compiling/analyzing/testing green in the meantime. Must switch to the explicit form once configured (also required if web is ever added, since web has no native config path). |
| Android Google Services Gradle plugin | Not applied yet | Applying `com.google.gms.google-services` without `google-services.json` present breaks the Gradle build; `flutterfire configure` applies it automatically once the file exists. |
| `AuthCancelledFailure` | New `Failure` subtype for a dismissed Google sign-in | Distinguishes "user changed their mind" from a real error so the login screen doesn't show an error banner for a non-error; `SignInController` treats it as a silent no-op. |
| Profile tab in Phase 1 | Minimal `AccountScreen` (identity + Logout only) | The spec lists "Logout" under Authentication's own scope, which needs a real trigger point — built honestly for just that, not a stand-in for the full Profile feature (avatar/units/theme/export), which is a later phase and will replace this screen. |
| Android/iOS build verification | Not possible in this environment — no Android SDK installed, no emulator/device connected, no macOS for iOS | Verified everything that could be: `flutter analyze` (zero issues), `flutter test` (unit + widget, real SQLite-backed backend tests, real Docker+Postgres backend run). `flutter build apk` was attempted and failed immediately on "No Android SDK found" — flagged rather than left silently unverified. |
| Chrome as a Phase 0 dev-verification surface | Retired for Phase 1+ | Confirmed by actually running it: `Firebase.initializeApp()` with no options throws `"FirebaseOptions cannot be null when creating the default app."` on web specifically (web has no native-config fallback the way Android/iOS do) — `DartError: Assertion failed ... firebase_core_web-3.9.1/lib/src/firebase_core_web.dart:331`. This is the exact, expected failure mode for the interim Firebase-init decision above, not a bug; it just means Chrome can no longer stand in for a real device once a feature depends on Firebase. `flutter test`'s widget tests are unaffected — they pump `LiftRytApp` directly and never call `main()`/`Firebase.initializeApp()`. |
| `Workout`/`WeightEntry` scope | Minimal now (id, user_id, name/weight, date) — full breakdown deferred | Dashboard needs real tables to query; the Workout Logger and Weight Tracking phases extend these models rather than replacing them, mirroring how `User` started minimal in Phase 1. |
| `recent_pr` | Schema (`RecentPr`) defined now, always returns `null` | A personal record needs per-exercise, per-set data that doesn't exist until the Workout Logger + Exercise Library phases land. Defining the contract now means the mobile widget never has to change when it's finally populated. |
| Weight logging offline support | Online-only for the Phase 2 quick action; `NetworkFailure` if offline | The spec calls for offline weight logging eventually, but a real write queue (retry-on-reconnect, conflict handling) is the Weight Tracking phase's scope. A half-built queue risks silently losing an entry — worse than an honest error. |
| Dashboard cache format | Raw JSON `Map` in a single `HiveBoxes.cache` box, not a generated Hive adapter | One aggregated, infrequently-changing API response doesn't justify `@HiveType` codegen; `toJson`/`fromJson` already exist for the network boundary. |
| Dashboard loading UX | One `AsyncValue`/one spinner for the whole screen, not per-card | The screen is one API call; six independently-popping-in skeletons would read as busy, working against the "calm, premium" brief. |
| Weekly Progress content | 7-day rolling window, count only — no goal number | No user-configurable weekly goal exists yet (a Profile-phase concept); showing a real count against an invented target would be fabricated data. |
| `Failure implements Exception` | Added to `core/error/failures.dart` | `FutureProvider`s (like `dashboardProvider`) need to `throw` a `Failure` to surface it as `AsyncValue.error` — Riverpod's idiom for a failed load. Lets `very_good_analysis`'s `only_throw_errors` pass without a workaround, and will recur for every future `FutureProvider`. |
| `one_member_abstracts` lint | Disabled project-wide in `analysis_options.yaml` | A single-method repository interface (`DashboardRepository`, `WeightRepository`) is the Repository Pattern's whole point — this recurs by design every feature, not an accidental over-abstraction. |
| `_with_set_detail` in `workout_repository.py` | A function, built inside each query, not a module-level constant | Building `selectinload()` at module-import time forces SQLAlchemy to configure mappers before every model is guaranteed to be imported (`app/main.py` never directly imports `app/db/base.py`; only Alembic and `conftest.py` do) — crashed the live app with `InvalidRequestError: ... expression 'Exercise' failed to locate a name` even though `pytest` passed. By the time a request is actually being handled, every model has been imported; a lazy function defers construction to then. |
| `Exercise` model scope | Minimal (`id`, `name`, `primary_muscle`) with a 41-item seed migration | The full Exercise Library (custom exercises, equipment metadata, admin curation) is a later phase; the Workout Logger only needs something to log against and filter by muscle group. |
| Active workout offline strategy | Entire in-progress session in Hive (zero network during logging) + a separate `PendingWorkoutRepository` sync queue for `finish()` | Logging must never depend on connectivity. The queue means even a failed or offline finish never loses data — it's retried opportunistically, not lost, and not blocked on a full connectivity-listener background-sync system that this phase doesn't need. |
| `FinishWorkoutUseCase` error handling | Never throws; always returns a `WorkoutCompletionResult` (server-enriched or local-only, distinguished by `isSynced`) | The celebration screen's immediate-feedback requirement (appear the instant Finish is tapped) is incompatible with waiting on — or failing on — a network call. |
| Prefilled sets (prefill/edit/duplicate) | Always start `isCompleted: false`, even when copying exact past values | The one remaining tap is also the user's chance to adjust today's numbers instead of blindly repeating last time's — recognition-and-confirm, not silent automation. |
| Workout Templates (spec item) | Satisfied via `getLatestByName` prefill, not a separate template entity | Starting a workout named "Push Day" already prefills from the last "Push Day" — a dedicated CRUD-managed template concept would duplicate this without adding capability the spec asked for. |
| Discard vs. delete interaction pattern | Confirm dialog for discarding an active session; undo-snackbar for deleting a past workout | Different real-world costs of getting it wrong: redoing a lost in-progress session by hand is expensive; undoing or re-entering one saved workout is not. See the Phase 3 UX decision log above for the full reasoning. |
| `active_workout_screen_test.dart` structure | Overrides only `ActiveWorkout.build()`, not the whole notifier | Every mutation method (`addExercise`, `setCompletion`, ...) is inherited unchanged, so the test exercises the real notifier logic — persistence and UI reactivity included — rather than a hand-rolled fake that could drift from the real implementation. |
| `find.bySemanticsLabel` matching in widget tests | Matched with a leading-anchor `RegExp`, not an exact `String` | An explicit `Semantics(label: ...)` wrapping `Text` children merges with those children's own automatic semantics labels (e.g. `"Sets: 0\nSets\n0"`), so an exact-string match against just the intended label never matches; a `RegExp('^Sets: 0')` anchors on the part this codebase actually controls. |
| "Categories" (spec item) | Reinterpreted as Movement Type: Compound / Isolation, not Strength/Cardio/Mobility | The logger only tracks weight × reps; a Cardio category would surface exercises with no way to log them, a UX dead end. Compound/Isolation is real, independent of muscle/equipment, and useful without promising unbuilt capability. |
| Custom exercises storage | One `exercises` table with a nullable `owner_user_id`, not a separate `custom_exercises` table | `workout_exercises.exercise_id` stays a single, uniform FK target regardless of origin — no unions, no dual-schema joins, and Exercise Intelligence queries later don't need to special-case custom exercises. |
| Exercise name uniqueness | Scoped: a composite `UniqueConstraint(owner_user_id, name)` plus a partial unique index on `name WHERE owner_user_id IS NULL` (built with both `postgresql_where` and `sqlite_where`) | NULLs are distinct under a plain composite constraint in both Postgres and SQLite, so global-name uniqueness needs the extra partial index; without `sqlite_where` too, the constraint would silently not exist in the test suite. |
| `equipment`/`movement_type` storage | Plain `String` columns + `CheckConstraint`, not a native Postgres `ENUM` type | A taxonomy expected to grow (more equipment types over time) is far cheaper to extend with an `ALTER ... ADD CONSTRAINT` than a Postgres `ALTER TYPE ... ADD VALUE`, which carries its own transactional restrictions. |
| "Admin-managed global exercises" | Curated via data migration (as in Phase 3's seed), not an admin UI/role system | No admin-role system exists anywhere else in the app; building one now for a single-owner project is scope nobody asked for. The `owner_user_id IS NULL` distinction already models "global" correctly regardless of how it's curated. |
| Deleting a custom exercise | Archives (`is_archived`) rather than hard-deleting | A hard delete would orphan or have to be blocked by any past workout referencing it, since `workout_exercises.exercise_id` denormalizes nothing else. Archiving declutters search while workout history stays intact — verified by a test that archives a used exercise and confirms its name still renders correctly in past-workout history. |
| "Recently used" exercises | Derived from `workout_exercises`/`workouts` via one aggregation query, not a stored "recently viewed" table | No extra write path, can't drift out of sync, and reflects what was actually trained rather than what was merely tapped on in the picker. |
| Equipment/movement-type filters | Live in the Library tab only, not the in-workout exercise picker | The picker is used one-handed, mid-set, fatigued (Phase 3's finding); adding two more filter-chip rows there works against that. The Library tab is the dedicated surface for thorough browsing. |
| Favorite add/remove persistence | Check-then-write, not a Postgres-specific `ON CONFLICT` upsert | Keeps the same code path correct under both the production Postgres database and the SQLite-backed test suite; favoriting is low-contention enough that the small race window is an acceptable trade-off. |
| `ExerciseRepository._favorite_join()` | One shared query builder joining `exercise_favorites`, reused by `search`, `get_detail`, and `recent_for_user` | Every read path needs `is_favorite` populated; building the join once avoids either duplicating it three times or a follow-up per-exercise query. |
| Favoriting UX | Optimistic (`FavoriteStarButton` flips instantly, syncs in the background, reverts silently on failure) — no loading spinner | Matches Phase 3's set-completion button precedent: a single, low-stakes, high-frequency tap should never feel like it's "loading." Contrast with the create/edit sheet's `SaveCustomExerciseController`, which does show loading state, because saving a form is a deliberate, waitable action. |
| `create_exercise_sheet.dart` reuse | One sheet serves both create and edit (`existing` param null vs. set) | The form is identical either way; a second near-duplicate widget would only exist to differ in a title string and a save-vs-update call. |
| Sign-out data clearing | `HiveService.clearUserScopedData()` clears both the `cache` and `activeWorkout` boxes, called after a successful sign-out | Latent bug this phase exposed: neither box was ever cleared on sign-out. Harmless when `cache` only held a dashboard summary; became a real cross-account data leak once it could hold another user's private custom exercises and favorites on a shared device. |
| Analytics/Exercise Intelligence architecture | One shared `analytics_service.py` engine backs both `GET /insights` and the `intelligence` field of `GET /exercises/{id}`; Exercise Intelligence extends the existing `features/exercises` module rather than becoming a new feature | This is what "Exercise Intelligence grows out of Analytics" means as code, not just navigation — one computation layer, two presentation surfaces, never two independently-maintained implementations of the same numbers. |
| Rolling windows vs. calendar months | 4-/8-week rolling windows throughout, sized by named constants in `analytics_config.py`, not calendar months or a user-facing date-range picker | Approved explicitly: rolling windows reflect real training cycles better than calendar boundaries (no "3rd of the month" distortion), and a picker is a control to learn before any insight appears (Hick's Law) for a benefit no one asked for. |
| Day-of-week performance insight | Dropped entirely, not built even gated | Approved explicitly, preferring fewer trustworthy insights over more speculative ones — most users don't train enough sessions per specific weekday for the comparison to mean anything, and a confidently-stated coin-flip damages trust in every other insight on the screen. |
| `recent_prs()` PR-detection algorithm | Walks each exercise's timeseries chronologically with a running best-so-far, not `best_one_rm_before()` reused across full history | `best_one_rm_before()` compares a workout against every *other* workout regardless of when it happened — correct for evaluating only the just-finished workout (Phase 3's original use), wrong when scanning retroactively, where an older workout must only be judged against what came before it. Caught by `test_analytics_service.py`, not by inspection. |
| `exercise_notes` | New table, one row per (user, exercise); clearing a note deletes the row rather than storing `''` | Mirrors `exercise_favorites`'s shape; "no note" and "a note that's blank text" are treated as the same state, not two. |
| Personal notes write path | Online-only today, but behind the same single `ExerciseRepository.updateNotes()` interface method every other write uses | Approved with the explicit condition that offline support be addable later without interface changes — satisfied: adding a queue later is an `ExerciseRepositoryImpl`-internal change only. |
| Notes save UX | A visible loading indicator + real error state (`SaveNotesController`), not `FavoriteStarButton`'s optimistic-instant-revert pattern | A note is free-text the user just typed; silently reverting typed text on a failed save is worse than a visible "couldn't save" — unlike a one-tap favorite toggle, there's real work to lose. |
| `ExerciseRepositoryImpl.getDetail()` caching | Extended to cache-and-fall-back like Dashboard/Insights, except a definitive `404` still surfaces immediately rather than falling back | Consistency with every other read-heavy screen's offline behavior, without hiding a real "this was deleted/archived" signal behind a stale cache. |
| Chart color | A single hue (`colors.primary`) for every trend chart, no per-section categorical palette | These are three unrelated single-metric charts, not a comparative multi-series view — one consistent accent reads as "trend indicator" and matches the calm/restrained visual language; status colors (success/warning) stay reserved for insight-dot semantics only, never chart series. |
| Progress Timeline: 1RM vs. Volume | A segmented toggle switching which single series renders, never both plotted on one chart | Avoids the dual-axis mistake (two measures, two scales, one chart) — a well-established data-visualization anti-pattern, not just a style preference. |
| `InsightItem`/`InsightRow` location | Promoted to `core/entities/` and `core/widgets/` rather than living in either `features/insights` or `features/exercises` | Both features need the identical narrative-sentence type and rendering; putting it in either feature would make the other depend on it, which cross-feature imports in this codebase otherwise avoid. |
| `CollapsibleSection` Material wrapping | Wraps `ExpansionTile` in `Material(type: MaterialType.transparency)` inside the decorated container | Flutter's own runtime assertion — `ListTile` painted directly inside a background-colored `Container` loses its ink-splash rendering. Caught by a widget test that actually taps the section, not by static analysis. |
| Widget-test scrolling for long screens | Deeper assertions on Exercise Detail (averages, sessions, notes) use `tester.scrollUntilVisible()`, not a single `pumpAndSettle()` | A plain `ListView(children: [...])` is still Sliver-backed; the default 800×600 test viewport only builds elements near the visible/cache region, so `find.text()` on far-down content returns nothing until the test scrolls there — a real Flutter testing gotcha, not a widget bug. |
| `WeightGoal` storage | Separate `weight_goals` table (`user_id` primary key), not a nullable column on `User` | A goal weight is a weight-tracking domain concept; putting it on `User` would mix auth/profile data with fitness data even though the relationship is 1:1. Mirrors `ExerciseNote`'s "no row means unset" shape. |
| Weight trend smoothing | A trailing 7-*measurement* moving average over same-day-averaged readings, not a raw connect-the-dots line or a strict calendar-week bucket | Daily body weight fluctuates from water/food; a raw line reads as noise. A trailing measurement count (not calendar days) stays meaningful for users who don't log every day. |
| Weight-entry uniqueness | No per-day uniqueness constraint; multiple same-day entries are averaged into one daily value for the trend | Avoids a breaking schema change to Phase 2's existing table and stays honest about a user who intentionally or accidentally logs twice in a day. |
| `GET /api/v1/weight-entries` | Repurposed as the summary read (was create-only in Phase 2); `POST` still creates | One path, one resource, both verbs — matches the `exercises` and `insights` routers' existing shape rather than adding a second `/weight-entries/summary` path. |
| `/weight-entries/goal` route ordering | Registered before `/weight-entries/{entry_id}` | Starlette matches routes in registration order; the literal `/goal` path must be tried before the `int` path-parameter route would otherwise attempt (and fail) to parse "goal" as an entry id. |
| `ProgressTimelineChart` location | Promoted from `features/exercises/presentation/widgets/` to `core/widgets/`, gained an optional `goalValue` reference line | Weight History's trend chart is the identical shape Exercise Detail already built; promoting it avoids cross-feature dependency, matching the `InsightItem`/`InsightRow` precedent. |
| Weight-mutation online-only guard | A shared `_guardOnline<T>()` helper in `WeightRepositoryImpl`, replacing Phase 2's inline try/catch | The same connectivity-check-then-map-exceptions shape now covers four methods (log/update/delete/goal) instead of being duplicated per method. |
| Dashboard Current Weight card tap target | Opens `WeightHistoryScreen` once data exists; opens the log sheet directly only when nothing has been logged yet | The card's tap and the Quick Actions "Track Weight" button previously did the identical thing — a real redundancy once there was somewhere more useful (history) to drill into. A brand-new user's first action still stays one tap. |
| Weight change color coding | Success-green only when moving toward a stated goal; otherwise neutral gray, never error-red | Body weight is sensitive and fluctuates naturally; a single reading moving the "wrong" way isn't a failure worth alarming on, and without a stated goal direction, "good" vs. "bad" isn't knowable at all. |
| `LogWeightSheet` date field | Optional tap-to-change chip defaulting to "Today," not a required field | Preserves Phase 2's zero-friction daily-log path (Hick's Law) while unlocking backdating and edit-in-place for the full history screen. |
| Weight-entry delete | Swipe-to-delete-with-undo only, reusing `StartWorkoutScreen`'s exact `Dismissible`/`Timer`/`SnackBarAction` pattern; no delete affordance inside the edit sheet | One consistent destructive-action idiom app-wide (Jakob's Law); a delete button beside a save button in the same form invites mis-taps on a one-handed screen. |
| `main.dart` Firebase init failure | Caught and swallowed, not left to crash `main()` | Mirrors the backend's lazy Firebase Admin init. Without a real project configured, the previous unguarded `await Firebase.initializeApp()` crashed before `runApp()` ever executed — the whole app failed to boot rather than degrading. `authStateProvider` already turns the resulting downstream "no app" errors into a clean signed-out `AsyncError`, so the app now boots to the Login screen and fails sign-in visibly instead of not booting at all. Verified live by actually running `flutter run -d chrome` before and after. |
| Avatar storage | Custom uploads in a new `avatar_override_path` column, separate from the Google-synced `avatar_url` | `avatar_url` is overwritten on every login by `get_current_user`'s Google sync; a custom upload sharing that column would be silently clobbered the next time the user signs in. `effective_avatar_url` resolves override-then-Google so both can coexist. |
| Units vs. theme storage | Units on the backend (`User.unit_preference`, account-wide); theme in local Hive (device-only, survives sign-out) | A unit preference describes the person (their body, wherever they sign in); a theme preference describes the device/moment. Syncing theme account-wide is a common but usually-unwanted behavior in real apps. |
| SQLite foreign-key enforcement in tests | `PRAGMA foreign_keys=ON` set via an `event.listens_for` connect hook in `conftest.py` | SQLite silently ignores every `ondelete="CASCADE"` without this pragma, so the test suite had never actually verified cascade-delete behavior — caught while writing the delete-account test, fixed once for the whole suite, not just that one test. |
| `unitPreferenceProvider` default | Kg while `me` is loading, erroring, or signed out — no third "unit unknown" state | Matches the backend column's own default; every existing widget test that doesn't override `meProvider` kept passing unchanged, since the fallback reproduces the pre-Profile-phase display exactly. |
| Avatar picker scope | Gallery-only, no camera option | Covers the real need ("set a photo of myself") with one decision point (Hick's Law) and avoids the camera permission surface for marginal benefit. |
| Privacy settings content | Data export + account deletion only — no invented tracking/analytics toggles | LiftRyt doesn't have a tracking system to toggle; a switch that controls nothing real is worse than no switch, and "privacy-focused" is better served by genuine transparency and control. |
| Delete-account confirmation UX | A single `AlertDialog` stating exactly what's lost, not a second screen or typed confirmation | Enough friction for an irreversible action without over-engineering a flow this app's stakes (a personal fitness log, not a financial/multi-user product) don't demand. |
| Chart accessibility | `Semantics(image: true, label: <computed summary>)` + `ExcludeSemantics` around the canvas, added once to the two shared chart widgets | `fl_chart` provides no screen-reader support on its own; fixing it at the shared-widget level (`ProgressTimelineChart`, `WeeklyBarChart`) covers all five chart usages across the app in two edits instead of five. |
| Avatar content-type validation | Sniffs the real file signature (magic bytes) instead of trusting the client-supplied `Content-Type` header | The header is spoofable — a request can label arbitrary bytes `image/png`. Verified with a test that a `<script>` payload labeled as PNG is rejected. |
| Rate limiting, CORS production domain, connection-pool tuning | Documented as deferred, not implemented | Each requires either new shared infrastructure (rate limiting) or real production data to size correctly (pool tuning) rather than a bounded code change — recorded explicitly so they're a known launch checklist item, not a silent gap. |
