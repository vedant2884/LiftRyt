# LiftRyt — Release Documentation (V1)

**Status:** Feature-complete. Nine phases shipped (Foundation through Production
Readiness Audit), plus a dedicated Product Polish pass. All code is staged;
nothing beyond code review and a Firebase project stands between this build
and a real device.

This document is the single technical and product reference for LiftRyt V1. It
assumes no prior context — a new engineer should be able to read this,
`docs/ARCHITECTURE.md`, and the code, and be productive without asking anyone
a question.

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [System Architecture](#2-system-architecture)
3. [Technology Stack](#3-technology-stack)
4. [Database Schema Overview](#4-database-schema-overview)
5. [API Overview](#5-api-overview)
6. [Feature Walkthrough](#6-feature-walkthrough)
7. [Engineering Decisions](#7-engineering-decisions)
8. [UX/HCI Decisions](#8-uxhci-decisions)
9. [Security Considerations](#9-security-considerations)
10. [Performance Optimizations](#10-performance-optimizations)
11. [Accessibility Features](#11-accessibility-features)
12. [Testing Strategy](#12-testing-strategy)
13. [Deployment Guide](#13-deployment-guide)
14. [Future Roadmap](#14-future-roadmap)
15. [Lessons Learned](#15-lessons-learned)
16. [Portfolio Summary](#16-portfolio-summary)

---

## 1. Executive Summary

### What LiftRyt is

LiftRyt is a mobile-first workout logging and analytics application. It has
two jobs, and only two: make logging a workout fast enough that it doesn't
interrupt the workout itself, and turn the resulting history into honest,
specific insight about how training is actually going.

### The problem it solves

Most workout-logging apps fail in one of two directions. Either they're
minimal loggers that store numbers and never turn them into anything — a
spreadsheet with better typography — or they're feature-bloated platforms
(social feeds, programs, marketplaces, subscriptions) where logging a set
requires navigating past everything else the product is trying to sell.
Neither respects the actual moment of use: standing at a rack, between sets,
with sweaty hands, one free hand, wanting to log a number and get back to
training.

LiftRyt is built around that moment. Every screen in the logging path is
designed to minimize taps and typing (auto-prefill from the last session,
large tap targets, no required fields beyond a number). Every screen outside
it — Insights, Exercise Detail, Weight History — exists to answer a specific
question about progress with real data, never a decorative chart.

### Target users

People who train with weights on a regular schedule (2+ sessions/week) and
want two things a spreadsheet and a bloated platform both fail to deliver
simultaneously: friction-free logging *and* trustworthy analysis of whether
what they're doing is working.

### Core value proposition

**Log a full workout in under a minute; let the data tell you the truth
about your progress.** LiftRyt remembers what was done last time (weight,
reps, exercise order) so a typical session is mostly confirmation taps, not
data entry — and the analytics engine only ever states what a real sample
size supports, including saying nothing rather than a confident guess when
the data is too thin.

---

## 2. System Architecture

### High-level architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         Flutter Mobile App                       │
│                                                                   │
│   presentation/  (screens, Riverpod providers, widgets)          │
│         │                                                        │
│   domain/        (entities, repository interfaces, usecases)     │
│         │                                                        │
│   data/          (Hive local cache, Dio remote datasource,       │
│                    repository implementations)                   │
└───────────┬───────────────────────────────────┬─────────────────┘
            │  HTTPS (Bearer: Firebase ID token) │  Google Sign-In
            ▼                                    ▼
┌───────────────────────────────┐   ┌────────────────────────────┐
│      FastAPI Backend           │   │   Firebase Authentication   │
│      (Docker container)        │   │   (Google Identity)         │
│                                 │   └──────────────┬─────────────┘
│  routes → services →            │                  │ verifies ID token
│  repositories → models          │◄─────────────────┘ (Admin SDK)
│                                 │
│  /uploads (StaticFiles, avatars)│
└───────────┬─────────────────────┘
            │ asyncpg (SQLAlchemy 2.0 async)
            ▼
┌────────────────────────────┐
│   PostgreSQL 16              │
│   (Docker container,         │
│    named volume: pgdata)     │
└────────────────────────────┘
```

One repository, two apps, one database. There is no message queue, no cache
layer (Redis, etc.), and no microservice boundary — at LiftRyt's scale (one
user's own data, queried by that user), a single Postgres instance with
indexed queries outperforms and outsimplifies any of that, and introducing
it now would be solving a scaling problem that doesn't exist yet (see
[§14](#14-future-roadmap) for when it would).

### Frontend architecture

Flutter, organized as **Clean Architecture per feature**, not per layer —
each feature (`auth`, `dashboard`, `workout`, `exercises`, `insights`,
`weight`) is a self-contained vertical slice:

```
lib/features/<feature>/
├── domain/
│   ├── entities/        plain Dart classes — no Hive/Dio/Riverpod imports
│   ├── repositories/    abstract interfaces the data layer implements
│   └── usecases/        one class per user action, calls the repository
├── data/
│   ├── models/          fromJson/toJson/toEntity — the DTO boundary
│   ├── datasources/     <feature>_local_datasource.dart (Hive)
│   │                    <feature>_remote_datasource.dart (Dio)
│   └── repositories/    implements the domain interface — online branch
│                        fetches + caches, offline branch reads the cache
└── presentation/
    ├── providers/       Riverpod (@riverpod, codegen) — the only layer
    │                    allowed to import Flutter widgets or Riverpod
    └── screens/, widgets/
```

**Dependency rule**: `presentation` depends on `domain`; `data` depends on
`domain`; `domain` depends on nothing else in the feature. Every layer is
independently testable, and a feature's storage or networking can be
swapped without touching its business logic or UI.

`lib/core/` holds everything cross-cutting so no feature reinvents it:
theming (`app_colors.dart`, `app_spacing.dart`, `app_radius.dart`,
`app_typography.dart`, `app_theme.dart`), error handling (`Result<T>`,
`Failure`, exceptions), networking (the shared `Dio` instance + three
interceptors), local storage (`HiveService`), routing (`go_router`,
`StatefulShellRoute.indexedStack`), and small shared widgets/utilities
(`SectionCard`, `ProgressTimelineChart`, `InsightRow`, `WeightUnit`,
`resolveAvatarUrl`) that more than one feature needs.

### Backend architecture

FastAPI, layered the same way top-to-bottom on every request:

```
Route (app/api/v1/routes/*.py)
   │   HTTP concerns only: parse request, call a service/repository,
   │   shape the response. Never touches the ORM directly.
   ▼
Service (app/services/*.py)
   │   Business logic that doesn't belong in a route or a repository —
   │   analytics computation, data export assembly, aggregation.
   ▼
Repository (app/repositories/*.py)
   │   Data access. Every feature repository extends a generic
   │   BaseRepository[Model] (get / get_multi / create / delete).
   ▼
Model (app/models/*.py)
       SQLAlchemy 2.0 ORM classes, async throughout.
```

Pydantic schemas (`app/schemas/*.py`) are the request/response contracts —
every route's input and output is an explicit, named schema, never a raw
dict or a blind `**request.dict()` into a model. `app/core/` holds
cross-cutting config (`config.py`, `pydantic-settings`), logging, and the
Firebase verification dependency (`security.py`). `app/db/` holds the async
engine/session and the declarative base Alembic autogenerates against.

### Database architecture

PostgreSQL 16, one schema, nine tables, all owned by `users` (directly or
transitively) with `ondelete="CASCADE"` foreign keys throughout — deleting a
user deletes everything they created, enforced at the database level, not
in application code. See [§4](#4-database-schema-overview) for the full
schema.

### Authentication flow

```mermaid
sequenceDiagram
    participant U as User
    participant M as Mobile App
    participant G as Google Sign-In
    participant F as Firebase Auth
    participant B as Backend (FastAPI)
    participant D as Postgres

    U->>M: Tap "Continue with Google"
    M->>G: GoogleSignIn.instance.authenticate()
    G-->>M: Google ID token
    M->>F: signInWithCredential(googleAuthProvider)
    F-->>M: Firebase User + ID token
    M->>B: GET /api/v1/auth/me (Authorization: Bearer <ID token>)
    B->>F: Admin SDK: verify_id_token(token)
    F-->>B: decoded claims (uid, email, name, picture)
    B->>D: SELECT ... WHERE firebase_uid = :uid
    alt first sign-in
        B->>D: INSERT new User row
    else returning user
        B->>D: UPDATE display_name/avatar_url if changed
    end
    D-->>B: User row
    B-->>M: UserRead (profile JSON)
    M->>M: authStateProvider emits signed-in → router redirects to Dashboard
```

Every subsequent request attaches the same Firebase ID token as a `Bearer`
header (`AuthInterceptor`); the backend re-verifies it on every call — there
is no separate backend-issued session token, so there is nothing for the
backend to mismanage the lifecycle of. The Firebase Admin SDK initializes
**lazily**, on first use rather than at process start, so the entire API
(and its test suite) works with zero Firebase configuration present; a
protected route returns a clean `503` instead of the whole process failing
to boot.

### Offline synchronization flow

Two different offline strategies, chosen per the actual risk profile of the
data:

**Active workout session (write-heavy, in progress) — local-first, zero
network:**

```mermaid
flowchart LR
    A[Start workout] --> B[ActiveWorkoutSession\nheld in Hive]
    B -->|every mutation| B
    B --> C{Tap Finish}
    C --> D[Compute local summary\nimmediately]
    D --> E[Clear active session]
    E --> F{Sync attempt}
    F -->|succeeds| G[Server-enriched result\nPRs, volume delta]
    F -->|fails / offline| H[Queue in\nPendingWorkoutRepository]
    H -.->|retried opportunistically\non next app open| F
    D --> I[Completion screen\nappears instantly, either way]
```

The in-progress session never makes a network call — every mutation
(add exercise, complete a set, adjust weight/reps) writes to Hive only.
`FinishWorkoutUseCase` never throws: it always produces a result the
completion screen can show immediately, then *attempts* to sync in the
background. If that fails, the session moves to a lightweight pending-sync
queue and is retried the next time the app's active-workout provider
initializes — never silently lost, never blocking the UI on a network call.

**Read-heavy screens (Dashboard, Insights, Weight History, Exercise
Detail) — fetch-cache-fallback:**

```mermaid
flowchart TD
    A[Screen requests data] --> B{Online?}
    B -->|yes| C[Fetch from API]
    C -->|succeeds| D[Cache raw JSON in Hive]
    D --> E[Render fresh data]
    C -->|fails| F{Cache exists?}
    B -->|no| F
    F -->|yes| G[Render cached data\nsilently — no error shown]
    F -->|no| H[NetworkFailure —\nhonest empty/error state]
```

This one pattern, implemented identically across every read-heavy
repository, means a transient network blip never blanks a screen that
already has data to show, while a genuinely first-ever load with no
connectivity gets an honest error instead of a fabricated empty state.

---

## 3. Technology Stack

| Layer | Choice | Why chosen | Trade-offs accepted |
|---|---|---|---|
| Mobile framework | **Flutter** | Single codebase for Android/iOS, mature ecosystem, first-class async/stream support that maps cleanly onto Riverpod. | No web/desktop target was prioritized; some platform-specific polish (haptics, native pickers) needs plugin bridges. |
| State management | **Riverpod 3, codegen (`@riverpod`)** | Compile-time-safe DI, testable providers (override in `ProviderScope` with no mocking framework needed for the provider graph itself), first-class `family`/`autoDispose` support the analytics/detail screens need. | Codegen means a `build_runner` step after every provider change — a real but accepted friction cost. |
| Routing | **go_router**, `StatefulShellRoute.indexedStack` | Declarative routing with a `redirect:` hook that made the auth guard a single function instead of scattering checks across every screen; preserves each tab's navigation stack when switching tabs. | More setup than `Navigator` 1.0 for a small app; pays off specifically because of the auth-gated shell. |
| HTTP client | **Dio** | Interceptor chain (auth, error normalization, logging) composes cleanly; typed exceptions instead of parsing raw `http` package responses by hand. | One more dependency than the stdlib `http` package; justified by the interceptor architecture. |
| Local storage | **`hive_ce` / `hive_ce_flutter`**, not `hive`/`hive_flutter` | The original `hive` package is effectively unmaintained; `hive_ce` is the actively maintained, API-compatible community fork. | A deviation from the "official" package name — confirmed as a deliberate choice, not an oversight, in the decision log. |
| Charts | **fl_chart** | Direct `LineChart`/`BarChart` control needed for the specific dataviz choices made (single-hue trend lines, no dual-axis, emphasized endpoints, tap tooltips) — a higher-level charting package would have fought these choices. | No built-in accessibility semantics — closed manually in Phase 8 (see [§11](#11-accessibility-features)). |
| Backend framework | **FastAPI** | Async-native end-to-end, automatic OpenAPI docs, Pydantic validation built in rather than bolted on. | Younger ecosystem than Django/Flask for some integrations; not a factor at this scope. |
| ORM | **SQLAlchemy 2.0, async (`asyncpg`)** | Matches FastAPI's async-native design end-to-end — no sync-in-async-context foot-guns anywhere in the request path. | Async SQLAlchemy's API surface is newer/less-documented than the sync ORM; every query in this codebase was written and verified against it directly. |
| Migrations | **Alembic**, async template | Autogenerates against the same declarative `Base` the app uses; every schema change in this project has a paired migration file, checked into history. | None significant at this scale. |
| Database | **PostgreSQL 16** | Real constraint enforcement (`CHECK`, partial unique indexes, `ON DELETE CASCADE`), the production target every migration is written and verified against. | SQLite used only for fast local test runs — see [§12](#12-testing-strategy) for how the two are kept honest with each other. |
| Auth | **Firebase Authentication (Google Sign-In)** | Offloads password storage, token issuance, and session security entirely to Firebase; the backend only ever verifies, never issues, a token. | Ties the app to a Firebase project (a real, documented setup step — see [§13](#13-deployment-guide)); accepted since building first-party auth is a large surface Firebase already solved correctly. |
| Deployment | **Docker Compose** (backend + Postgres) | One command brings up a working local environment; the same `Dockerfile` is the production build artifact. | No orchestration (Kubernetes, etc.) — not needed at single-instance scale; see [§14](#14-future-roadmap). |
| Result/error handling | **Hand-rolled `Result<T>`** (Dart sealed classes) | Dart 3 sealed classes + exhaustive `switch` give the same ergonomics as `Either` without a `dartz`/`fpdart` dependency for what amounts to one small type. | A team already fluent in `fpdart` might prefer the standard library; the hand-rolled version has zero learning curve for a new contributor reading this codebase. |

---

## 4. Database Schema Overview

```mermaid
erDiagram
    USERS ||--o{ WEIGHT_ENTRIES : logs
    USERS ||--o| WEIGHT_GOALS : sets
    USERS ||--o{ EXERCISES : "owns (custom)"
    USERS ||--o{ EXERCISE_FAVORITES : favorites
    USERS ||--o{ EXERCISE_NOTES : annotates
    USERS ||--o{ WORKOUTS : logs
    EXERCISES ||--o{ WORKOUT_EXERCISES : "used in"
    WORKOUTS ||--o{ WORKOUT_EXERCISES : contains
    WORKOUT_EXERCISES ||--o{ WORKOUT_SETS : contains

    USERS {
        int id PK
        string firebase_uid UK
        string email UK
        string display_name
        string avatar_url
        string avatar_override_path
        string unit_preference
        datetime created_at
        datetime updated_at
    }
    WEIGHT_ENTRIES {
        int id PK
        int user_id FK
        float weight_kg
        date logged_at
        datetime created_at
    }
    WEIGHT_GOALS {
        int user_id PK_FK
        float goal_weight_kg
        datetime updated_at
    }
    EXERCISES {
        int id PK
        string name
        string primary_muscle
        string equipment
        string movement_type
        int owner_user_id FK "nullable = global"
        bool is_archived
        datetime created_at
    }
    EXERCISE_FAVORITES {
        int user_id PK_FK
        int exercise_id PK_FK
        datetime created_at
    }
    EXERCISE_NOTES {
        int user_id PK_FK
        int exercise_id PK_FK
        string notes
        datetime updated_at
    }
    WORKOUTS {
        int id PK
        int user_id FK
        string name
        datetime performed_at
        datetime completed_at "nullable = in progress"
        string notes
        datetime created_at
    }
    WORKOUT_EXERCISES {
        int id PK
        int workout_id FK
        int exercise_id FK
        int order_index
    }
    WORKOUT_SETS {
        int id PK
        int workout_exercise_id FK
        int set_number
        float weight_kg
        int reps
    }
```

**Notable design choices** (full reasoning in [§7](#7-engineering-decisions)
and the decision log):

- **One `exercises` table, not two.** Global (admin-curated) and custom
  (user-created) exercises share one table, distinguished by whether
  `owner_user_id` is null. `workout_exercises.exercise_id` never has to
  know or care which kind it references.
- **`avatar_url` vs. `avatar_override_path`.** The former is synced from
  Google on every login; the latter is a user-uploaded photo. Kept
  separate so a custom upload is never silently overwritten by the next
  Google sync — `User.effective_avatar_url` resolves override-then-Google.
- **`weight_goals` and `exercise_notes` are "no row means unset."**
  Neither is a nullable column on a parent table; clearing a goal or a
  note deletes the row rather than storing an empty/null value, so "unset"
  and "set to nothing" are never two different states to reason about.
- **Scoped uniqueness on `exercises.name`.** A composite
  `UniqueConstraint(owner_user_id, name)` covers per-user custom-name
  uniqueness; a **partial unique index** (`WHERE owner_user_id IS NULL`,
  built with both `postgresql_where` and `sqlite_where`) covers
  global-name uniqueness — because NULLs are distinct under a plain
  composite constraint in both databases.
- **`equipment`/`movement_type` are `String` + `CheckConstraint`, not a
  native Postgres `ENUM`.** A taxonomy expected to grow is far cheaper to
  extend with `ALTER ... ADD CONSTRAINT` than a Postgres `ALTER TYPE`.
- **Every foreign key cascades on delete.** Deleting a `User` row deletes
  every row that depends on it, at the database level — verified by a
  test, and by the fact that SQLite's test runs now enforce this too (see
  [§12](#12-testing-strategy)).

**Migration history** (10 files, `apps/backend/alembic/versions/`):
`56490b94a5da` baseline → `a96d152e032f` users → `14d1e28ed05f` workouts +
weight_entries → `5faac5dc072f` exercises/workout_exercises/workout_sets
(schema) → `1115020f32a8` seed 41 exercises (data) → `c7e4f18a92b3`
exercise management schema (favorites, equipment/movement_type, ownership)
→ `d18f6c40b7e2` backfill exercise metadata (data) → `e4a7b21c9f56`
exercise_notes → `8df56258e7ea` weight_goals → `0789f4d8f942` user
preferences + avatar override.

---

## 5. API Overview

Base path: `/api/v1`. Every route except `/health` (unversioned, root) and
static file serving under `/uploads` requires `Authorization: Bearer
<Firebase ID token>` and resolves the caller via that token — **no route
anywhere accepts a caller-supplied `user_id`**; every response is
implicitly scoped to `current_user`.

| Method | Path | Purpose |
|---|---|---|
| `GET` | `/health` | Unversioned infra check — service + DB connectivity. No auth. |
| `GET` | `/auth/me` | Fetch (and auto-create/sync on first call) the caller's profile. |
| `GET` | `/dashboard` | The Dashboard's single aggregate read (today's workout, streak, current weight, weekly progress, recent PR). |
| `GET` | `/weight-entries` | Weight summary: raw entries, smoothed trend, goal progress. |
| `POST` | `/weight-entries` | Log a new weight reading. |
| `PATCH` | `/weight-entries/{entry_id}` | Edit an existing reading. |
| `DELETE` | `/weight-entries/{entry_id}` | Delete a reading. |
| `PATCH` | `/weight-entries/goal` | Set or clear (`null`) the goal weight. |
| `GET` | `/exercises` | Search/filter (name, muscle, equipment, movement type, favorites-only). |
| `GET` | `/exercises/recent` | Exercises actually trained recently, most-recent-first. |
| `POST` | `/exercises` | Create a custom exercise (`409` on a name collision). |
| `GET` | `/exercises/{id}` | Detail: stats, Exercise Intelligence, personal note. |
| `PATCH` | `/exercises/{id}` | Edit a custom exercise (owner-only, `404` otherwise). |
| `DELETE` | `/exercises/{id}` | Archive a custom exercise (owner-only). |
| `POST` / `DELETE` | `/exercises/{id}/favorite` | Favorite/unfavorite any visible exercise. |
| `PATCH` | `/exercises/{id}/notes` | Set/clear a personal note on any visible exercise. |
| `POST` | `/workouts` | Finish and sync a completed workout. |
| `GET` | `/workouts` | List recent workouts. |
| `GET` | `/workouts/latest?name=` | Most recent workout with a given name (prefill source). |
| `GET` | `/workouts/{id}` | Full workout detail. |
| `PATCH` | `/workouts/{id}` | Edit a past workout. |
| `DELETE` | `/workouts/{id}` | Delete a workout. |
| `GET` | `/insights` | Account-wide analytics: story, consistency, volume, muscle balance, movers, recent PRs. |
| `PATCH` | `/users/me/preferences` | Update the unit preference (`kg`/`lb`). |
| `POST` | `/users/me/avatar` | Upload a custom avatar (JPEG/PNG/WebP, ≤5MB, signature-validated). |
| `DELETE` | `/users/me/avatar` | Remove the custom avatar, reverting to the Google-synced photo. |
| `GET` | `/users/me/export` | Full account data export (JSON). |
| `DELETE` | `/users/me` | Permanently delete the account and all associated data. |

Interactive OpenAPI docs are available at `/docs` on any running instance.

---

## 6. Feature Walkthrough

**Sign in.** "Continue with Google" — one tap, no forms, no passwords. A
cancelled sign-in fails silently (no error banner for a non-error); an
actual failure shows one.

**Dashboard.** The home screen and control center: today's workout status,
current streak, current weight (tap to view full history), most recent
personal record, a 7-day progress strip, and three Quick Actions (Log
Workout / Track Weight / View Analytics). One API call, one loading state,
real empty states for a brand-new account — nothing fabricated.

**Workout Logger.** Start a workout (quick-start chips from recent workout
names, or type a new one) → add exercises (search, muscle-group chips, or
the Recent shortcut) → log sets. Every set auto-prefills from the last time
that exercise was performed; completing a set auto-appends the next one at
the same weight/reps, so a 3-set exercise is three confirming taps, not
three data-entry events. Finish shows a celebration screen instantly,
regardless of connectivity — a workout is never lost even if the sync call
fails.

**Exercise Library / Management.** Fast client-side search with relevance
ranking, muscle/equipment/movement-type filters, favorites, a "Recent"
view derived from actual training history (not a separately tracked
"viewed" list), and user-created custom exercises alongside the
admin-curated global set.

**Exercise Detail (Exercise Intelligence).** Per-exercise deep dive: typed
insight sentences (strength change, plateau detection, new personal
records — each gated by a minimum sample size), a progress timeline chart
(toggle between estimated 1RM and volume), lifetime averages, session
history, and a personal note field.

**Insights.** The account-wide analytics hub: a headline "story" (3–5
synthesized sentences on what improved and what deserves attention),
always visible, with every supporting chart (consistency, volume, muscle
balance, movers, recent PRs) collapsed by default behind progressive
disclosure. Every row that names an exercise taps straight through to that
exercise's Detail screen.

**Weight Tracking.** A dedicated history screen: an editable list of
entries (swipe-to-delete-with-undo), a smoothed 7-reading trend chart with
an optional goal-weight reference line, and goal progress ("3.2 kg to
go"). Weight change is never color-judged without a stated goal, and never
shown in alarm red — body weight is sensitive data.

**Profile.** The personal control center: avatar (upload from the photo
library, or remove to revert to the Google-synced photo), Preferences
(theme — System/Light/Dark; units — kg/lb, applied everywhere a weight
appears), Your Data (full export via the OS share sheet), and Account
(sign out; delete account, behind a confirmation dialog stating exactly
what's lost).

---

## 7. Engineering Decisions

The full, phase-by-phase decision log (60+ entries with reasoning) lives in
`docs/ARCHITECTURE.md`. The decisions below are the ones that shaped the
system, not a single screen.

### Major architectural decisions

- **One monorepo, not two.** A feature (an API endpoint + the screen that
  calls it) lands as one reviewable change, not two out-of-sync repos.
  This stops paying off only if mobile and backend ever need independent
  release trains — neither applies here.
- **Async end-to-end on the backend.** SQLAlchemy 2.0 async + `asyncpg` +
  async Alembic, matching FastAPI's async-native design in every
  session/repository/route signature. No sync-in-async-context foot-guns
  anywhere in the request path.
- **`Result<T>` instead of exceptions crossing layers.** Data sources
  throw exceptions; repositories catch them and return `Result<T>`
  (`Ok`/`Err`); presentation code exhausts the `Result` via `switch`,
  never `try/catch`s. This makes every failure mode explicit at the type
  level rather than discoverable only by reading implementation.
- **Offline-first is per-feature, not a blanket policy.** The active
  workout session is fully local-first (zero network while logging, a
  pending-sync queue on finish) because losing in-progress training data
  is unacceptable. Read-heavy screens use fetch-cache-fallback because a
  stale-but-present view beats a blank one. Low-frequency writes (weight
  logging, notes, avatar, preferences) are deliberately **online-only**
  — a half-built write-queue for something logged once a day risks
  silently losing data, which is worse than an honest "you're offline."
  Each choice was made against the actual cost of getting it wrong for
  that specific data, not applied uniformly.
- **One `analytics_service.py` powering two surfaces.** The account-wide
  Insights tab and the per-exercise Exercise Intelligence section share a
  single computation layer (`session_timeseries_for_exercise()` is the
  shared primitive). This is what "Exercise Intelligence grows out of
  Analytics" means as code, not just as a navigation label — one
  computation layer, never two independently-maintained implementations
  of the same numbers.
- **Nothing analytics-related is pre-aggregated or cached.** Every
  insight, trend, and average is computed on request from indexed SQL.
  At the scale of one user's own workout history, this is simpler and
  faster than a materialized cache that could silently drift from the
  source data — revisit only if real usage data says otherwise (see
  [§14](#14-future-roadmap)).
- **One `exercises` table for global and custom exercises**, not two,
  distinguished by a nullable `owner_user_id`. Every downstream query
  (workout logging, analytics) treats them identically — no unions, no
  dual-schema joins, no special-casing that would only grow more painful
  as Exercise Intelligence deepened.

### Trade-offs considered, and why alternatives were rejected

- **`dartz`/`fpdart` for `Either`** — rejected in favor of a hand-rolled
  `Result<T>`. Dart 3 sealed classes + exhaustive `switch` deliver the
  same ergonomics for one small type without a dependency and its
  learning curve for future contributors.
- **A separate `custom_exercises` table** — rejected. Would force
  `workout_exercises.exercise_id` to be a union type or require dual
  joins everywhere, and every future analytics query would need to
  special-case which table it was reading from.
- **An admin role/UI for curating global exercises** — rejected. No
  admin-role system exists anywhere else in the app; the
  `owner_user_id IS NULL` distinction already models "global" correctly
  regardless of how those rows are curated (a data migration, in this
  project's case).
- **A native Postgres `ENUM`** for `equipment`/`movement_type` — rejected
  in favor of `String` + `CheckConstraint`. A taxonomy expected to grow
  is far cheaper to extend with `ALTER ... ADD CONSTRAINT` than a
  Postgres `ALTER TYPE ... ADD VALUE`, which carries its own
  transactional restrictions.
- **Hard-deleting a custom exercise** — rejected in favor of archiving
  (`is_archived`). A hard delete would either orphan or have to block
  deletion of any past workout referencing it; archiving removes it from
  search while workout history stays intact, verified by a test that
  archives a used exercise and confirms its name still renders correctly
  in past-workout history.
- **A connectivity-listener-driven background sync system** for the
  workout pending-sync queue — rejected in favor of opportunistic retry
  (on next app open). The data is never at risk either way since it
  stays queued until it succeeds; a full background-sync system is real
  infrastructure this app's actual risk profile doesn't need.
- **Syncing theme preference account-wide** (like units) — rejected. A
  unit preference describes the person (the same body, any device); a
  theme preference describes the device/moment, and most apps that sync
  it account-wide get complaints, not gratitude, for doing so.

---

## 8. UX/HCI Decisions

Every screen in LiftRyt was built against a specific, named usability
principle, not general taste. The most consequential:

- **Fitts's Law** — the workout logger's set-complete button is the
  largest target in its row (44dp, circular), because it's the action
  taken after *every* set, by far the highest-frequency tap in the app.
- **Hick's Law** — Quick Actions on the Dashboard are exactly three, no
  more; quick-start workout chips are capped at 5. Adding options slows
  down the decision the control exists to make quickly.
- **Miller's Law** — the Weekly Progress card shows exactly 7 dots (the
  last 7 days), a chunk size that maps directly onto "the last week" and
  is scannable at a glance without counting.
- **Jakob's Law (consistency)** — the Consistency and Volume charts share
  an identical visual shape so scrolling between them reads as one
  learned language, not two; swipe-to-delete-with-undo is the *only*
  destructive-list-item pattern anywhere in the app (workouts, weight
  entries) rather than a different idiom per screen.
- **Progressive disclosure** — the Insights tab leads with a synthesized
  narrative ("story") always visible; every supporting chart is collapsed
  by default behind a tap. This is applied at the screen level, not just
  within one widget.
- **Recognition over recall** — the exercise picker uses muscle-group
  chips (all 7 visible, one tap), not a dropdown; the Profile screen is
  four named sections rather than a flat settings list, each one's
  purpose legible from its heading alone.
- **Nielsen's error prevention, applied asymmetrically on purpose** —
  discarding an in-progress workout session requires a confirm dialog
  (re-logging it by hand is real, costly effort); deleting an
  already-saved workout uses a lower-friction undo-snackbar (trivially
  reversible). The asymmetry reflects the actual cost of getting each one
  wrong, not a desire for visual consistency.
- **Honesty over confidence** — every insight-generating rule is gated by
  a named minimum sample size; a day-of-week "you perform better on
  Mondays" insight was deliberately never built because most users don't
  train enough sessions per specific weekday for the comparison to mean
  anything. A confidently-stated coin-flip damages trust in every other
  insight on the screen.
- **No fabricated data, anywhere.** The original Weekly Progress spec
  implied a goal number; none exists, so the card reports real days
  completed out of 7, not a count against an invented target. Weight
  change is only color-judged as "on track" when a real goal exists to
  judge it against — otherwise it's shown as plain fact.
- **Semantics describe meaning, not appearance.** Screen-reader labels
  are written as "Current weight: 82.0 kilograms. Tap to view history,"
  not a description of the card's visual layout — WCAG's
  info-and-relationships principle, applied everywhere a `Semantics`
  wrapper appears in this codebase.

---

## 9. Security Considerations

A dedicated audit (Phase 9) covered this systematically; full findings are
in `docs/ARCHITECTURE.md`'s Phase 9 section. Summary:

**Fixed during the audit:**

- **Avatar upload content-type spoofing.** `UploadFile.content_type` is
  client-supplied and trivially forged. Validation now sniffs the actual
  file signature (JPEG/PNG/WebP magic bytes) instead of trusting the
  header — verified by a test asserting a `<script>` payload labeled
  `image/png` is rejected with `415`.
- **A test-fidelity gap, not a production bug**: SQLite silently ignores
  `ondelete="CASCADE"` unless `PRAGMA foreign_keys=ON` is set per
  connection. The whole backend test suite had been running against a
  database that never enforced any FK constraint it declared (Postgres,
  the real deployment target, enforces them by default). Fixed once in
  `conftest.py`, applying to every existing test.

**Reviewed, no issue found:**

- **Authorization / IDOR.** Every route derives its subject from
  `current_user` via the Firebase-token dependency; no route accepts a
  caller-supplied `user_id`. Every entity-scoped mutation additionally
  checks per-row ownership (`get_owned`) before acting, and returns `404`
  rather than `403` for something not owned by the caller — the response
  doesn't confirm another user's resource even exists.
- **Secrets and logging hygiene.** No hardcoded API keys or secrets
  anywhere in the mobile codebase. The mobile logging interceptor logs
  only method/URL/status, in debug builds only — never headers or
  bodies, so a bearer token can't leak through app logs. No `debug=True`
  anywhere in the FastAPI app.
- **SQL injection / mass assignment.** 100% SQLAlchemy ORM with
  parameterized queries; every write goes through an explicit Pydantic
  schema naming its exact fields.
- **Path traversal on `/uploads`.** Avatar paths are always
  server-generated from `current_user.id` (an integer), never from
  user-supplied text — no user-controlled path component exists, on top
  of Starlette's own `StaticFiles` traversal protection.
- **Firebase Admin lazy init.** Means the API never has an implicit
  requirement to have a secret present at boot; endpoints that don't need
  auth work with zero configuration, and protected ones fail with a
  clear `503` rather than the whole process refusing to start.

**Documented, deliberately deferred** (real launch-checklist items, not
silent gaps):

- **No rate limiting** on any endpoint. Doing it properly needs a shared
  store for distributed rate state, not an in-process counter — real
  infrastructure, not a bounded code change.
- **`cors_origins` is dev-only** (`localhost`, `10.0.2.2`). Already
  externalized via `Settings`/env var — setting it to the real production
  domain is a deploy-time step.
- **No connection-pool tuning** — left at SQLAlchemy defaults, reasonable
  for current scale; revisit with real production traffic data.

**Secrets management**: Firebase service account keys and
`google-services.json`/`GoogleService-Info.plist`/`firebase_options.dart`
are all `.gitignore`d; nothing sensitive is committed to source control.

---

## 10. Performance Optimizations

- **One aggregate API call per screen**, not N+1 chatty requests. The
  Dashboard, Insights, and Weight History screens each fetch one composed
  response built server-side, rather than the client stitching together
  several separate calls.
- **Fetch-cache-fallback everywhere read-heavy.** A cache hit renders
  instantly regardless of network latency; a slow or failed network call
  never blocks a screen that already has data to show.
- **Client-side search with relevance ranking** for the exercise library.
  At the current scale (dozens of exercises per user, not thousands),
  fetching once and filtering in memory is faster per-keystroke than a
  server round trip, and works offline once fetched. Explicitly
  documented as a trade-off that would need revisiting for a
  large-scale, user-generated exercise library.
- **`selectinload` for nested data**, e.g. the data-export service
  fetches every workout with its exercises and sets in a bounded number
  of queries rather than N+1 per workout.
- **Indexed lookup columns throughout** — every foreign key and every
  column used in a `WHERE`/`ORDER BY` on a hot path (`logged_at`,
  `performed_at`, `completed_at`, `firebase_uid`, `email`) is indexed.
- **`pool_pre_ping=True`** on the async database engine — a dropped or
  stale Postgres connection is detected and replaced automatically
  rather than surfacing as a request failure.
- **Analytics computed on demand, not pre-aggregated.** A deliberate
  simplicity-over-premature-optimization choice: indexed SQL aggregation
  at this data scale is simpler *and* faster than a materialized cache
  that could drift from the source of truth.
- **Local-first workout logging** removes network latency from the
  logging path entirely — every mutation while a workout is in progress
  is a synchronous Hive write, not a round trip.

---

## 11. Accessibility Features

- **Chart accessibility.** `fl_chart` (the charting library) provides no
  built-in screen-reader support — a canvas paints pixels with nothing
  for VoiceOver/TalkBack to announce. Both shared chart widgets
  (`ProgressTimelineChart`, `WeeklyBarChart`, used across five screens)
  wrap their canvas in `Semantics(image: true, label: <computed
  one-sentence summary>)` with `ExcludeSemantics` around the canvas
  itself — e.g. "Chart from 82.0 kg to 79.5 kg, down overall."
- **Meaning-based semantic labels throughout**, not visual descriptions —
  "Current weight: 82.0 kilograms. Tap to view history." rather than
  anything describing the card's appearance (WCAG info-and-relationships).
- **Reduce-motion respected everywhere**, not overridden. Every animated
  transition checks `MediaQuery.disableAnimations` and drops to 0ms
  duration when the OS accessibility setting is on, rather than the app
  deciding it knows better.
- **Full tooltip coverage.** Every icon-only control (`IconButton`,
  `FloatingActionButton`) has an explicit `tooltip` — verified by a
  project-wide grep during the Phase 8 polish pass, not assumed.
- **Minimum tap target sizing.** The workout logger's set-complete button
  is a deliberate 44dp circular target — the single highest-frequency
  tap in the app gets the largest, most forgiving hit area.
- **Never color-alone signaling for anything that matters.** Weight
  change is only ever success-green or neutral gray, never color-coded
  red for a value moving the "wrong" way — and only colored at all when
  a stated goal makes "right"/"wrong" meaningful in the first place.
- **Consistent, theme-aware color tokens.** Every color in the app
  resolves through a single `ThemeExtension` (`AppColors`) with matched
  light/dark values, so dark mode is a first-class, tested target rather
  than an afterthought inversion.

---

## 12. Testing Strategy

### Backend

- **Real in-memory SQLite** (`sqlite+aiosqlite`) per test, not mocked
  repositories — actual SQL, actual constraints, actual queries, with
  only the Firebase token-verification boundary mocked
  (`security._get_firebase_app`, `security.firebase_auth.verify_id_token`).
  Everything below that (user creation, sync-on-login, every repository
  method) is exercised for real.
- **`PRAGMA foreign_keys=ON`** set via an `event.listens_for` connect
  hook in `conftest.py` — without this, SQLite silently ignores every
  `ondelete="CASCADE"` the schema declares, which would have let the
  entire suite pass while cascade-delete behavior was actually broken.
  This single fix retroactively hardened every existing test in the
  suite, not just the one that surfaced the gap.
- **Boundary testing at every threshold.** Insight rules (strength
  change, plateau detection) are tested at, just under, and just over
  their minimum-sample-size cutoff — not just "does it work with plenty
  of data."
- **104/104 tests passing**, `ruff check` and `black --check` both clean.

### Mobile

- **Mocktail-based repository unit tests** for every repository
  implementation — every branch of the fetch-cache-fallback and
  online-only-guard patterns is exercised (online success, online
  failure with cache, online failure without cache, offline with cache,
  offline without cache).
- **Riverpod `ProviderScope(overrides:)` widget tests** — screens are
  tested by overriding the specific provider they depend on with a fake
  implementation, never by mocking Flutter's widget tree.
- **One full app-shell test** (`app_shell_test.dart`) proving the router,
  auth guard, and bottom-navigation tab switching work end-to-end for
  both a signed-in and a signed-out session.
- **91/91 tests passing**, `flutter analyze` zero issues,
  `dart format --set-exit-if-changed` clean.

### A third tier: live verification

Beyond unit/widget tests, every phase was verified against a real,
running system before being considered done: `docker compose up --build`,
migrations applied against live Postgres, health check and auth-boundary
checks via `curl` against the actual running server. This caught issues
unit tests structurally can't (e.g., a lazy-`selectinload`-at-import-time
bug that passed every mocked test but crashed the live app on first
request — see `docs/ARCHITECTURE.md`'s decision log).

### Notable testing lessons (see [§15](#15-lessons-learned) for the full list)

A plain `ListView(children: [...])` is still Sliver-backed internally, so
a widget test's default 800×600 viewport only *builds* elements near the
visible region — deep content needs `tester.scrollUntilVisible()` (for
content not yet in the tree) or `tester.ensureVisible()` (for content
already in the tree but off-screen). Both variants of this gotcha were
hit and documented across different phases.

---

## 13. Deployment Guide

### Backend

```bash
cp apps/backend/.env.example apps/backend/.env
docker compose up --build -d
docker compose exec backend alembic upgrade head
curl http://localhost:8000/health
# {"status":"ok","service":"liftryt-api","database":"connected"}
```

Postgres is exposed on host port `5433` (not `5432`) to avoid clashing
with other local Postgres instances. Uploaded avatars persist in a named
Docker volume (`backend_uploads`), separate from the Postgres volume
(`pgdata`).

To tear down: `docker compose down` (add `-v` only if you intend to
discard the database and uploaded files — not done by default).

### Mobile

```bash
cd apps/mobile
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

`10.0.2.2` is the Android emulator's alias for the host machine; use
`localhost` for the iOS simulator, or your machine's LAN IP for a
physical device. `API_BASE_URL` is read at build time via
`String.fromEnvironment` (`lib/core/config/env.dart`) — never hardcoded.

### Firebase (required for sign-in to work end-to-end)

1. Create a Firebase project in the console; enable Google as a sign-in
   provider.
2. Download a service account key (Project settings → Service accounts →
   Generate new private key) → save as
   `apps/backend/firebase-service-account.json` (gitignored), or point
   `FIREBASE_SERVICE_ACCOUNT_PATH` at it.
3. From `apps/mobile/`, run `flutterfire configure` — generates
   `lib/firebase_options.dart`, `android/app/google-services.json`,
   `ios/Runner/GoogleService-Info.plist` (all gitignored).
4. In `apps/mobile/lib/main.dart`, switch
   `Firebase.initializeApp()` to
   `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`.

Without these steps, everything still builds, analyzes, and tests green —
the app boots to the Login screen and fails sign-in cleanly (a real,
visible error) rather than crashing on launch; `/api/v1/auth/me` returns
`503` if a protected route is somehow reached without a configured
backend.

### Docker

`docker-compose.yml` defines two services:

- **`db`** — `postgres:16-alpine`, healthchecked (`pg_isready`), data in
  the `pgdata` named volume.
- **`backend`** — built from `apps/backend/Dockerfile`, depends on `db`
  being healthy, mounts `app/` and `alembic/` for live-reload in
  development (`uvicorn --reload`), uploads persisted in
  `backend_uploads`.

### Environment variables

**Backend** (`apps/backend/.env`, see `.env.example`):

| Variable | Default | Purpose |
|---|---|---|
| `PROJECT_NAME` | `LiftRyt API` | OpenAPI title. |
| `ENV` | `development` | Environment tag. |
| `DATABASE_URL` | `postgresql+asyncpg://gymist:gymist_dev_password@localhost:5433/gymist` | Async Postgres connection string — DB user/password/name predate the rebrand and are unchanged (infra credentials, not product branding). |
| `DATABASE_ECHO` | `false` | SQLAlchemy query logging toggle. |
| `FIREBASE_SERVICE_ACCOUNT_PATH` | `firebase-service-account.json` | Path to the Firebase Admin SDK service account key. |
| `CORS_ORIGINS` | `["http://localhost", "http://10.0.2.2"]` | Allowed origins — **must be set to the production domain before a public release.** |
| `UPLOADS_DIR` | `uploads` | Where avatar uploads are written/served from; overridable so tests use a throwaway directory. |

**Mobile** (build-time, via `--dart-define`):

| Variable | Default | Purpose |
|---|---|---|
| `API_BASE_URL` | `http://10.0.2.2:8000` | The backend's base URL. |

---

## 14. Future Roadmap

### Nice-to-have features

- Camera option for avatar capture (currently gallery-only, a deliberate
  V1 scope decision — see [§8](#8-uxhci-decisions)).
- User-configurable weekly workout goal (the Dashboard's Weekly Progress
  card currently reports real days completed with no invented target,
  since no goal concept exists yet).
- Workout templates as a first-class, separately manageable entity
  (currently satisfied implicitly via "start a workout with the same
  name" prefilling from history).
- Day-of-week performance insights, once a user's training volume is
  high enough for the comparison to be statistically meaningful (rejected
  for V1 specifically because it wasn't, for typical training volumes).
- Push notifications / training reminders.
- Multi-language support (all copy is currently English-only, not
  externalized to a localization system).

### Scalability ideas

- **Materialize/cache analytics** if the on-demand SQL aggregation
  approach stops being fast enough at real usage scale — deliberately
  not built now, since it would introduce a cache-drift risk this app's
  current scale doesn't justify.
- **Move avatar storage to object storage** (S3-compatible) instead of a
  local Docker volume, once running more than one backend instance makes
  local-disk storage a single point of failure.
- **A background job queue** (e.g. for data export generation) if
  exports grow large enough that synchronous generation inside a request
  becomes a latency problem.
- **Horizontal scaling of the backend** — the current single-container
  deployment has no shared state preventing multiple instances behind a
  load balancer once avatar storage is moved off local disk.

### Production infrastructure improvements

- **Rate limiting** on auth, upload, and export endpoints — needs a
  shared store (Redis or similar) for distributed rate state.
- **CI pipeline** (`.github/workflows/ci.yml`): `flutter analyze && flutter
  test` and `ruff check . && black --check . && pytest` on every push/PR
  — the intended shape has been documented since Phase 0 but every run
  so far has been manual.
- **Structured logging and error tracking** (e.g. Sentry) — current
  logging is `logging.basicConfig` to stdout; sufficient for development,
  not for production incident response.
- **Connection-pool tuning** based on real production traffic, rather
  than the current SQLAlchemy defaults.
- **Automated end-to-end tests against a real Firebase project** — every
  test in this codebase deliberately mocks the Firebase boundary; a
  small suite of true end-to-end tests against a real (test) Firebase
  project would catch integration issues those tests structurally can't.

---

## 15. Lessons Learned

### Engineering lessons

- **A test suite is only as honest as its constraints.** SQLite silently
  ignoring `ondelete="CASCADE"` without an explicit pragma meant the
  entire backend suite had "passed" cascade-delete behavior it never
  actually verified, for the whole project's history until Phase 7
  exposed it. The fix (one connection hook) retroactively hardened every
  test that came before it — a reminder to periodically ask not just "do
  the tests pass" but "what would have to be true for a bug here to
  actually fail a test."
- **Lazy initialization at module scope is a real footgun.** Building
  `selectinload()` at import time (rather than inside the function that
  uses it) forced SQLAlchemy to configure mappers before every model was
  guaranteed to be imported — passed every `pytest` run, then crashed the
  live app on its first real request. The fix generalizes: anything that
  depends on "has everything been imported yet" should be deferred to
  first-use, not decided at import time.
- **Business-logic bugs hide in "obviously correct" reused code.**
  `recent_prs()`'s first implementation reused a helper built for a
  narrower case (evaluating only the just-finished workout against
  everything else) to retroactively scan full history — which silently
  judged older workouts against newer ones that hadn't happened yet at
  the time. Caught by a test asserting an exact expected count, not by
  code review; a reminder that "this helper already exists and looks
  related" is not the same as "this helper does what I need here."
- **Widget-test viewports have their own laziness rules**, independent
  of `ListView.builder`'s. A plain `ListView(children: [...])` still only
  *builds* elements near the visible region in a test's default
  800×600 viewport — `scrollUntilVisible` (content not yet in the tree)
  and `ensureVisible` (content in the tree but off-screen) are different
  tools for what looks like the same symptom, and picking the wrong one
  produces a confusing, unrelated-looking failure.

### Product lessons

- **Honest empty states build more trust than fake data.** Every screen
  in this app was built with its real empty state from day one (a
  Dashboard for a brand-new account, an Insights tab below the data
  threshold) rather than shipped with placeholder/mock data "to be
  replaced later" — which meant there was never a moment where a
  reviewer or user could catch the product lying about what it knew.
- **Redundant affordances are a real, findable class of bug.** The
  Dashboard's Current Weight card and the Quick Actions "Track Weight"
  button did the identical thing for five phases before Weight Tracking
  (full) gave the card somewhere more useful to lead — a UX audit found
  this exact redundancy, not a spec review.
- **A feature's "full" scope is often better discovered by shipping a
  deliberately minimal slice first.** Weight Tracking, Profile, and
  Exercise Management all started as small, explicitly-scoped slices in
  earlier phases (documented as such at the time) before their dedicated
  phases filled them out — each later phase extended real, working code
  instead of replacing a guess.

### UX lessons

- **Progressive disclosure scales better than restraint alone.** The
  Insights tab could have simply shown fewer charts to stay uncluttered;
  instead it shows all of them, collapsed, behind a headline story —
  getting the calm-and-uncluttered goal without sacrificing the depth a
  user who wants it can reach in one tap.
- **Consistency is a testable property, not just a feeling.** Several
  real inconsistencies (a missing loading-state animation, a missing FAB
  tooltip, zero chart accessibility) were only found by a dedicated
  audit pass that treated "does this match the pattern established
  elsewhere" as a checklist item, not by continuing to build features
  and hoping consistency held.
- **Sensitive data deserves UI restraint, not just correctness.** Weight
  change being "never red" isn't a visual-design preference — it's a
  considered response to the fact that body weight fluctuates naturally
  and a workout app has no business editorializing a number it doesn't
  have the context (goal direction, intent) to judge.

---

## 16. Portfolio Summary

**LiftRyt** is a full-stack, production-architected workout logging and
analytics application — Flutter (Riverpod, Clean Architecture, offline-first
local storage) on the frontend, FastAPI (async SQLAlchemy 2.0, PostgreSQL,
Firebase Authentication) on the backend, containerized with Docker Compose.

Built across nine phases plus a dedicated polish pass and a security/
production-readiness audit, it demonstrates:

- **Clean Architecture applied consistently** across two separate stacks
  (Dart and Python), each with an identical layering discipline
  (presentation/domain/data on mobile; route/service/repository/model on
  the backend) and zero circular dependencies between features.
- **Real offline-first engineering**, not a buzzword: an active workout
  session that never touches the network, a pending-sync queue that
  guarantees no data loss on a failed sync, and a fetch-cache-fallback
  pattern applied identically across every read-heavy screen.
- **A from-scratch analytics engine** producing typed, sample-size-gated
  insights shared between an account-wide dashboard and a per-exercise
  deep dive — the same computation layer powering two distinct UI
  surfaces, not two parallel implementations.
- **Deliberate, documented product judgment** — 60+ logged engineering
  and UX decisions, each with its reasoning and the alternative it beat,
  covering everything from database schema shape to color-coding ethics
  around sensitive health data.
- **A genuine security and production-readiness audit**, not a checkbox:
  a real spoofable-header vulnerability found and fixed with a test
  proving it, plus a latent test-infrastructure gap (SQLite silently
  ignoring cascade deletes) discovered and closed retroactively across
  the whole suite.
- **183 automated tests** (100 backend, 83 mobile) across unit, widget,
  and live-Docker-verified integration tiers, with zero linter/analyzer
  warnings on either stack.

**One-line summary for a resume:** *LiftRyt — a full-stack mobile workout
analytics app (Flutter/FastAPI/PostgreSQL) built with Clean Architecture,
offline-first sync, a custom analytics engine, and a documented
production-readiness audit; 183 automated tests, zero lint warnings.*
