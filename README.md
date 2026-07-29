# LiftRyt

A premium, mobile-first workout logging and analytics app. Logging a full
workout should take under a minute — LiftRyt remembers what you did last
time so you only update today's numbers.

This is a portfolio project built to production standards: Clean
Architecture, Repository Pattern, offline-first data, and a restrained,
Linear/Stripe/Apple-Fitness-inspired design system rather than a generic
Material template.

**[RELEASE.md](RELEASE.md)** is the complete technical and product
reference — architecture, database schema, API, engineering/UX decisions,
security, testing, deployment, and roadmap. `docs/ARCHITECTURE.md` is the
underlying phase-by-phase build log RELEASE.md is distilled from.

**[docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)** covers deploying LiftRyt for
real-world use: FastAPI on Render, Postgres on Supabase, and building a
release APK to share directly — separate from the local Docker Compose
setup below, which is unaffected.

## Status

**Phase 0 — Project Foundation: done.** Repo scaffold, Flutter clean-
architecture shell (theming, routing, error handling, networking, local
storage, DI), FastAPI async backend (health check, repository base,
Alembic), Docker Compose for local Postgres — all wired together and
verified end-to-end.

**Phase 1 — Authentication: code complete, needs a Firebase project to run
live.** Google Sign-In, persistent login, logout, protected routes, and
automatic profile creation are all built and tested (backend: real
SQLite-backed tests + a live Docker/Postgres run; mobile: `flutter analyze`
zero issues, full test suite green, live Chrome debug session). The one
thing left is a manual step only the project owner can do — creating a
Firebase project and running `flutterfire configure` — see
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#still-required-from-the-project-owner)
for the exact steps.

**Phase 2 — Dashboard: done.** Today's Workout, Workout Streak, Current
Weight, Recent Personal Record, Weekly Progress, and Quick Actions — a real
control center, not an analytics page, backed by real (currently mostly
empty, for a fresh account) data. No placeholder widgets, no fake data:
every card has a genuine repository, an honest empty state, and loading/
error handling. `flutter analyze` zero issues, 16/16 mobile tests, 16/16
backend tests, verified against a live Docker/Postgres run.

**Phase 3 — Workout Logger: done.** Built as the product, not a feature:
a local-first active session (Hive, zero network while logging), a
pending-sync queue so a finished workout is never lost, auto-prefill of
the next set on completion, and a "Great Session 💪" celebration screen
that always appears instantly regardless of connectivity. `flutter
analyze` zero issues, 26/26 mobile tests, 29/29 backend tests, verified
against a live Docker/Postgres run with real seeded exercise data.

**Phase 4 — Exercise Management: done.** Reframed from a static "Exercise
Library" into the foundation the rest of the app builds on: fast client-
side search with relevance ranking, muscle/equipment/movement-type
filters, favorites, recently-used (derived from real workout history, not
a tracked "viewed" list), and user-created custom exercises alongside the
admin-curated global set — one `exercises` table, not two, so
Exercise Intelligence never has to special-case either kind later. A new
Library tab replaces the old placeholder; the in-workout picker stays
deliberately simple. `flutter analyze` zero issues, 41/41 mobile tests,
46/46 backend tests, verified against a live Docker/Postgres run with
hand-verified backfilled exercise metadata.

**Phase 5 — Analytics & Exercise Intelligence: done.** One connected
system, not two: a new Insights tab tells a story (what improved, what
deserves attention) with every supporting chart tucked behind progressive
disclosure, and Exercise Detail — LiftRyt's signature screen — grows a full
intelligence section (typed insights, a progress timeline, lifetime
averages, session history, personal notes), all sharing one backend
analytics engine. Nine real questions answered, nothing decorative added;
a day-of-week "you perform better on Mondays" insight was deliberately
left out because the data can't support it honestly at typical training
volumes. `flutter analyze` zero issues, 54/54 mobile tests, 72/72 backend
tests, verified against a live Docker/Postgres run.

**Phase 6 — Weight Tracking (full): done.** A dedicated Weight screen
replaces Phase 2's log-only slice: an editable history (edit or swipe-to-
delete-with-undo any entry), a smoothed 7-reading trend chart with an
optional goal line, and goal-weight progress tracking. The Dashboard's
Current Weight card now drills into this screen once data exists (Quick
Actions still covers fast daily logging), removing the redundant tap
target the two previously shared. `flutter analyze` zero issues, 70/70
mobile tests, 87/87 backend tests, verified against a live Docker/Postgres
run.

**Phase 7 — Profile (full): done.** `ProfileScreen` replaces the Phase 1
identity-plus-logout stand-in with a real personal control center: avatar
upload (with removal reverting cleanly to the Google-synced photo), a
kg/lb unit preference applied consistently everywhere a weight appears
(Dashboard, Weight, Workout logging, Exercise Detail, Insights), theme
switching (System/Light/Dark, persisted locally), a full data export
shared via the OS share sheet, and account deletion with cascading
backend cleanup. `flutter analyze` zero issues, 83/83 mobile tests, 99/99
backend tests, verified against a live Docker/Postgres run.

**Phase 8 — Product Polish: done.** A dedicated pass across the app
found and fixed three concrete inconsistencies rather than re-doing work
already built incrementally: `ProfileScreen` now fades between loading/
data/error states like every other top-level screen; both shared chart
widgets (`ProgressTimelineChart`, `WeeklyBarChart`) gained real
screen-reader accessibility (`fl_chart` provides none on its own); and
the Weight History FAB gained the tooltip its Exercise Library
counterpart already had.

**Phase 9 — Production Readiness Audit: done.** A security/architecture
review across the whole codebase. Fixed: avatar uploads now validate the
real file signature instead of a spoofable `Content-Type` header
(verified by a test that a script payload labeled as PNG is rejected);
a testing-infrastructure gap where SQLite silently ignored every
`ondelete="CASCADE"` in the whole suite (fixed once in `conftest.py` via
`PRAGMA foreign_keys=ON`, applying retroactively to every test). Reviewed
with no issue found: authorization/IDOR safety, secrets/logging hygiene,
SQL injection and mass-assignment surface, upload path traversal.
Documented as deliberately deferred for a real launch: rate limiting,
production CORS origins, connection-pool tuning, and CI automation — see
`docs/ARCHITECTURE.md`'s Phase 9 section for the full reasoning behind
each. `flutter analyze` zero issues, 83/83 mobile tests, 100/100 backend
tests, verified against a live Docker/Postgres run.

**Phase 10 — Final Code Review: done.** A Staff/Principal-level pass over
the entire codebase looking for duplication, dead code, architecture
violations, performance bottlenecks, and test-coverage gaps. Fixed: an
N+1 query in the insights/dashboard analytics path (2N+2 queries down to
N+2 per request); four repositories' near-identical Dio error-mapping
code consolidated into one shared `guardDioCall` helper; four screens'
duplicated loading/error widgets consolidated into shared `LoadingView`/
`ErrorView`; a genuine Clean Architecture violation where the auth
feature's domain repository interface imported a data-layer model
directly, fixed by introducing the missing `UserProfile` domain entity;
and a real test-coverage gap where `export_service.py`'s nested
workout/exercise/set export path had never been exercised with seeded
data. See `CODE_REVIEW.md` for the full findings, what was and wasn't
changed, and the production-readiness assessment. `flutter analyze` zero
issues, 91/91 mobile tests, 104/104 backend tests, verified against a
live Docker/Postgres run.

LiftRyt is feature-complete, documentation-complete, and has passed a
final production-readiness code review — **Version 1.0**. See
`docs/ARCHITECTURE.md` for the full decision log and phase-by-phase
history, and `CODE_REVIEW.md` for the closing engineering review.

## Tech stack

| Layer | Choice |
|---|---|
| Frontend | Flutter, Riverpod (codegen), go_router, Dio, `hive_ce` |
| Backend | FastAPI, SQLAlchemy 2.0 (async), Alembic |
| Database | PostgreSQL |
| Auth | Firebase Authentication (Google Sign-In) |
| Charts | fl_chart (added when the analytics phase starts) |
| Deployment | Docker |

## Quickstart

### Backend + database

```bash
cp apps/backend/.env.example apps/backend/.env
docker compose up --build -d
curl http://localhost:8000/health
# {"status":"ok","service":"liftryt-api","database":"connected"}
```

Postgres is exposed on host port `5433` (not the default `5432`) to avoid
clashing with other local Postgres instances — see `docker-compose.yml`.

Run migrations inside the running container:

```bash
docker compose exec backend alembic upgrade head
```

### Firebase (required for sign-in to actually work)

1. Create a Firebase project, enable Google as a sign-in provider.
2. Download a service account key → save as
   `apps/backend/firebase-service-account.json`.
3. From `apps/mobile/`, run `flutterfire configure`.
4. In `apps/mobile/lib/main.dart`, switch `Firebase.initializeApp()` to
   `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`.

Without this, everything else still builds, analyzes, and tests green — the
`/api/v1/auth/me` endpoint returns a `503` and the login button will fail,
both cleanly.

### Mobile app

```bash
cd apps/mobile
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

`10.0.2.2` is the Android emulator's alias for the host machine; adjust for
iOS simulator (`localhost`) or a physical device (your machine's LAN IP).

### Backend tests (no Docker required)

```bash
cd apps/backend
python -m venv .venv && .venv/Scripts/activate
pip install -r requirements.txt -r requirements-dev.txt
ruff check . && black --check .
pytest
```

### Mobile tests

```bash
cd apps/mobile
flutter analyze
flutter test
```

## Repository layout

```
gymist/           # repo root folder name — predates the LiftRyt rebrand, kept as-is
├── apps/
│   ├── mobile/     # Flutter app — see apps/mobile/lib/features/README.md
│   └── backend/    # FastAPI app
├── docs/           # Architecture, and the roadmap for the rest of the doc set
└── docker-compose.yml
```

## License

MIT — see [LICENSE](LICENSE).
