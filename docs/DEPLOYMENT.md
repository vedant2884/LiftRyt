# Deploying LiftRyt (Phase 1: manual APK distribution)

This is the Phase 1 deployment path: a FastAPI backend on **Render**, Postgres
on **Supabase**, Firebase Authentication unchanged, and a release APK you
build and hand to friends/family directly (no Play Store yet). Everyone can
use the app from anywhere without your computer running.

```
Flutter APK (manual install)
        │
        ▼
Firebase Authentication   (unchanged — same project as local dev)
        │
        ▼
FastAPI backend (Render)
        │
        ▼
PostgreSQL (Supabase)
```

Local Docker development (`docker compose up`) is untouched by any of this —
these are two independent paths that happen to share the same codebase.

Assumes you're starting from a fresh clone of this repo.

## 1. Create the Supabase Postgres database

1. Create a project at [supabase.com](https://supabase.com) (free tier is
   plenty for this phase).
2. In the dashboard: **Project Settings → Database → Connection string**.
   Supabase shows several connection modes — **use "Session pooler" or
   "Direct connection", not "Transaction pooler" (port 6543)**. The
   transaction pooler doesn't support the prepared statements the app's
   Postgres driver (`asyncpg`) uses by default, which shows up as
   intermittent "prepared statement already exists" errors under real
   traffic. At friends-and-family scale, the direct/session connection is
   simpler and has plenty of headroom.
3. Supabase gives you a `postgresql://...` URL. **Change the scheme to
   `postgresql+asyncpg://`** — the app's driver needs that prefix:
   ```
   postgresql+asyncpg://postgres:<password>@<host>:5432/postgres
   ```
   Keep this string somewhere safe — it's your `DATABASE_URL` for both
   Render (step 3) and running migrations (step 4).

## 2. Deploy the FastAPI backend to Render

1. Push this repo to GitHub (Render deploys from a Git repo).
2. In the [Render dashboard](https://render.com): **New → Web Service**,
   connect the repo.
3. **Root Directory**: `apps/backend`
4. **Runtime**: Python 3 (Render reads `apps/backend/runtime.txt` and
   provisions that version automatically).
5. **Build Command**:
   ```
   pip install -r requirements.txt
   ```
6. **Start Command**:
   ```
   uvicorn app.main:app --host 0.0.0.0 --port $PORT
   ```
   (`$PORT` is injected by Render — don't hardcode a port.)
7. Add the environment variables from the table in step 3 below.
8. Deploy. Render terminates HTTPS for you automatically — no certificate
   setup needed. Your backend URL will look like
   `https://liftryt-api.onrender.com`.
9. Confirm it's alive: `curl https://<your-render-url>/health` should
   return `{"status":"ok","service":"liftryt-api","database":"connected"}`.

   Note: Render's free tier spins the service down after ~15 minutes idle
   and takes ~30-60s to wake back up on the next request — the first
   request after a quiet period will feel slow. Fine for this phase; a
   paid tier removes it if it becomes annoying.

## 3. Configure environment variables

Set these on the Render service (**Environment** tab). This mirrors
`apps/backend/.env.example` — read that file's comments for more context
on each.

| Variable | Value | Notes |
|---|---|---|
| `PROJECT_NAME` | `LiftRyt API` | Shown in OpenAPI docs. |
| `ENV` | `production` | Informational, shows in startup logs. |
| `DATABASE_URL` | your Supabase URL from step 1 | Must use `postgresql+asyncpg://`. |
| `DATABASE_ECHO` | `false` | Never `true` in production (dumps every SQL statement to logs). |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | the service account key's JSON contents | See below — Render has no file-mount, so this replaces the local `FIREBASE_SERVICE_ACCOUNT_PATH` file. |
| `CORS_ORIGINS` | `["http://localhost", "http://10.0.2.2"]` | Only matters for browser callers — the mobile app isn't subject to CORS. Leave as-is unless you have an actual cross-origin browser use case. |
| `UPLOADS_DIR` | `uploads` | Where avatar uploads are written on the Render instance's local disk. |
| `LOG_LEVEL` | `INFO` | `DEBUG`/`INFO`/`WARNING`/`ERROR`. |

**Getting `FIREBASE_SERVICE_ACCOUNT_JSON`**: Firebase console → Project
settings → Service accounts → Generate new private key. This downloads a
`.json` file — open it, copy its *entire contents*, and paste that as the
env var's value in Render (Render env vars support multi-line values). This
is the same Firebase project already used locally — nothing changes on the
Firebase side.

⚠️ Note on `UPLOADS_DIR`: Render's free/starter web services have an
**ephemeral filesystem** — anything written to disk (avatar uploads) is
lost on every redeploy or restart. Fine to ignore for Phase 1 testing;
flagged again in the Phase 2 recommendations below since it's a real gap
once people are actually relying on uploaded avatars persisting.

## 4. Run Alembic migrations against Supabase

Run this from your own machine (simplest — Render's free tier doesn't give
you an easy interactive shell), with `DATABASE_URL` pointed at Supabase:

```bash
cd apps/backend
# Windows PowerShell:
$env:DATABASE_URL = "postgresql+asyncpg://postgres:<password>@<host>:5432/postgres"
# macOS/Linux:
export DATABASE_URL="postgresql+asyncpg://postgres:<password>@<host>:5432/postgres"

alembic upgrade head
```

Re-run this any time you pull new migrations. Nothing about this step
differs from running it locally against Docker Postgres — same `alembic`
config, same command.

## 5. Point Flutter at the production backend

The app's backend URL is entirely controlled by one build-time value —
`API_BASE_URL`, read in `lib/core/config/env.dart` — no source changes
needed to switch environments:

```bash
cd apps/mobile

# Local dev (Android emulator) — unchanged, this is the default:
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000 --dart-define=APP_ENV=development

# Local dev on a physical device over the same WiFi:
flutter run --dart-define=API_BASE_URL=http://<your-computer-LAN-IP>:8000 --dart-define=APP_ENV=development

# Production:
flutter run --dart-define=API_BASE_URL=https://<your-render-url> --dart-define=APP_ENV=production
```

`APP_ENV` doesn't change any behavior today — it's there so "which
environment" is a real, named value (matching the backend's own `ENV`
setting) instead of something inferred from the URL, ready for anything
that wants to branch on it later.

## 6. Build the release APK

**One-time setup — generate a signing keystore** (skip this and the APK
still builds fine, just signed with the debug keystore — see the note
below):

```bash
keytool -genkey -v -keystore apps/mobile/android/liftryt-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias liftryt
```

It'll prompt for a keystore password, your name/org details, and a key
password — keep these safe, you'll need them for every future release
build. Then:

```bash
cp apps/mobile/android/key.properties.example apps/mobile/android/key.properties
```

Edit `key.properties` with the passwords/alias you just chose. Both
`key.properties` and the `.jks` file are gitignored — **never commit
either**.

If you skip this step entirely, `flutter build apk --release` still
works — it falls back to Flutter's debug keystore automatically. That's
completely fine for handing an APK to friends/family (Android's
"unknown sources" install warning is identical either way); the only
reason to set up real signing is so a *future* update APK has the same
signature as this one, letting people upgrade in place instead of
uninstalling first.

**Build it:**

```bash
cd apps/mobile
flutter build apk --release \
  --dart-define=API_BASE_URL=https://<your-render-url> \
  --dart-define=APP_ENV=production
```

**Output**: `apps/mobile/build/app/outputs/flutter-apk/app-release.apk`

## 7. Share the APK

1. Send `app-release.apk` to friends/family via any file-sharing method
   (Drive, Dropbox, direct transfer, etc.) — it's a normal file.
2. On their Android phone, they'll need to allow installs from the source
   they used (Settings → Apps → Special access → Install unknown apps →
   allow for that app), then open the APK to install.
3. First launch: they sign in with Google, same as you do locally —
   Firebase Auth is the same project, so this works identically to local
   dev.

## Troubleshooting

- **"Couldn't load dashboard" / network errors in the app**: double-check
  `API_BASE_URL` was actually passed at build time (`--dart-define` is
  compile-time — a plain `flutter run`/rebuild without it silently reverts
  to the default). Confirm the Render URL directly with `curl
  https://<url>/health` first.
- **401/503 on every request that needs auth**: check
  `FIREBASE_SERVICE_ACCOUNT_JSON` is set on Render and is the *raw JSON
  contents*, not a file path.
- **Alembic can't connect**: confirm you're using the Session
  pooler/Direct connection string (not the Transaction pooler), and that
  the scheme is `postgresql+asyncpg://`.

## Phase 2 (not part of this deployment)

Not implemented here, by design (see the request that drove this phase) —
worth revisiting once Phase 1 is in real use: CI/CD, Play Store listing,
crash reporting, analytics/monitoring, push notifications, automatic
in-app updates, and persistent file storage for avatar uploads (Render's
free-tier ephemeral disk loses them on every redeploy — an S3-compatible
bucket, e.g. Supabase Storage, would fix this without changing the upload
API shape).
