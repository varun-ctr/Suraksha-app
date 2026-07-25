# 1. Environment Setup

## What was implemented in this repository

| Artifact | Status |
|---|---|
| `.env.development.example` | ✅ Created |
| `.env.staging.example` | ✅ Created |
| `.env.production.example` | ✅ Created |
| `.gitignore` updated to allow `.env.*.example` | ✅ Done |
| `scripts/check-env.mjs` — pre-build validation | ✅ Created and tested |
| `EXPO_PUBLIC_ENVIRONMENT` wired into Sentry | ✅ Done (`05-Monitoring.md`) |
| Typed loader + fail-fast validation | ✅ **Already existed** — not rebuilt |

### On the typed loader

`core/config/config.ts` already provides exactly what Task 1 asks for:
`validateConfig()` returning `{ok, missing}`, `assertConfig()` throwing a
`ValidationError`, a REQUIRED/RECOMMENDED split, and placeholder detection for
the Maps key. Building a second loader alongside it would be the unnecessary
refactoring this phase's brief forbids, and would create two sources of truth
for what "configured" means.

**One real bug was found and fixed in it.** `RECOMMENDED_VARS` checked
`EXPO_PUBLIC_REVENUECAT_IOS_KEY` and `..._ANDROID_KEY`. Those variables exist
nowhere — `purchasesService.ts` reads `..._IOS_API_KEY` and
`..._ANDROID_API_KEY` (with `_API_`), which is also what `.replit` sets. The
check was therefore doubly wrong: it always warned about two unused variables,
and never warned when the real RevenueCat keys were missing — the only case it
existed to catch. Corrected to the actual names.

### Runtime vs. build-time validation — why both

They cover different failure windows and are deliberately not merged:

| | `core/config/config.ts` | `scripts/check-env.mjs` |
|---|---|---|
| When | App startup | Before a build |
| Missing REQUIRED | Renders `ConfigErrorScreen` | Exits 1 |
| Missing RECOMMENDED | Warns, only in `__DEV__` | **Exits 1 for production** |
| Placeholder values | Maps key only | Maps, EAS project ID, `example.com`, Apple TODOs |
| Environment mismatch | — | Detected |

The runtime behaviour is correct for a safety app: a user mid-emergency must
never be locked out by a config problem, so the app degrades rather than
crashes. The consequence is that a misconfigured production build ships,
installs, launches, and *then* misbehaves — silently, in the two cases that
matter most:

- No `EXPO_PUBLIC_SENTRY_DSN` → every telemetry module no-ops. 50 events emit
  nothing. The release is entirely unmonitored and nothing warns.
- No `EXPO_PUBLIC_BACKEND_URL` → `apiClient` skips every request. OTP sign-in,
  Sakhi chat, and nearby-places are inert.

`check-env.mjs` moves that check earlier and makes it blocking for production.

**Usage:**
```sh
node scripts/check-env.mjs development
node scripts/check-env.mjs production --env-file artifacts/suraksha/.env.production
```

Verified across four cases: complete production config (pass), placeholders plus
an `EXPO_PUBLIC_ENVIRONMENT` mismatch (fail, both reported), missing Sentry DSN
in production (fail), and the same file checked as staging (pass, with the
production-only variable flagged as a warning).

---

## Environment migration guides

**None of the following was executed** — all require console access. These are
the exact steps, not a summary of them.

### Supabase

1. Create project `suraksha-staging` in the same region as production.
2. **Enable the `pg_cron` extension before running migrations.** Dashboard →
   Database → Extensions → `pg_cron`. This ordering is not optional:
   `003_cleanup_jobs.sql` wraps `cron.schedule` in an exception handler that
   *silently skips* if the extension is absent. Migrations then report success
   with no cleanup job, and the write-hot `rate_limit_counters` and
   `sos_idempotency_cache` tables grow unbounded.
3. Copy the connection string → set `SUPABASE_DB_URL` locally.
4. `cd artifacts/api-server && pnpm migrate`
5. Verify: `SELECT * FROM cron.job;` must contain the cleanup entry.
6. Run `migrations/tests/verify_backend_hardening.sql`. **This is the
   acceptance test** — it asserts RLS behaviour including that `anon` can
   neither read nor write `community_reports`.
7. Schedule the `journey-deadline-check` Edge Function at `* * * * *`.
   Nothing in the repository does this; without it, server-side journey-overdue
   escalation does not run at all.
8. Seed synthetic data only. **Never copy production rows** — they are real
   people's emergency contacts and location history.

### Firebase

1. Create project `suraksha-staging`.
2. Enable Authentication → Email/Password, Google, Apple.
3. Register iOS and Android apps using the **same** bundle ID
   (`com.sakhisuraksha.app`) — staging is a separate project, not a separate app.
4. Download `google-services.json` / `GoogleService-Info.plist`.
5. Copy the web config into `.env.staging` (`EXPO_PUBLIC_FIREBASE_*`).
6. Generate a service-account JSON → staging backend's `FIREBASE_SERVICE_ACCOUNT`.
7. **APNs/FCM:** upload the APNs auth key (`.p8`) to the staging project too.
   Push tokens are project-scoped, so a staging build registers tokens that
   production cannot deliver to, and vice versa.

### RevenueCat

Already partially separated — the only service that is. `.replit` shows
distinct `REVENUECAT_TEST_STORE_APP_ID`, `..._APPLE_APP_STORE_APP_ID`, and
`..._GOOGLE_PLAY_STORE_APP_ID`.

1. Staging uses the **test store** key (`test_…`), already present.
2. Confirm the entitlement identifier matches what the app checks:
   `"Suraksha Pro"`, with `"pro"` as a legacy fallback (`purchasesService.ts`).
3. Point the staging webhook at the staging backend; set a **different**
   `REVENUECAT_WEBHOOK_SECRET` per environment.

### OpenAI

1. Create a separate API key for staging.
2. **Set a hard monthly spend cap on it.** `/sakhi/chat` does not enforce
   authentication and its rate limiter is per-process, so the effective limit is
   30/hr × N instances — a cost-abuse vector documented in
   `docs/devops/10-Infrastructure-Security.md`.
3. Set a production cap as well.

### Google Maps / Places

1. Separate API keys per environment, so test traffic cannot exhaust the
   production quota.
2. Restrict each: iOS by bundle ID, Android by package + SHA-1, Places by IP.
3. Set quota alerts at 80% (`06-Alerts.md`).

### Sentry

**Already implemented in code this phase** — `crashReporting.ts` now sends
`environment`, `release`, and `dist`.

1. One Sentry project is sufficient; separate by the `environment` tag rather
   than by project.
2. Set `EXPO_PUBLIC_ENVIRONMENT` per build profile.
3. Scope alert rules to `environment:production` so staging noise never pages
   anyone (`06-Alerts.md`).

### Push notifications

1. Staging Firebase project needs its own APNs key and FCM config (above).
2. Expo push tokens are tied to the EAS project; a separate EAS project for
   staging is optional and probably not worth the overhead.
3. Verify: `notification_token_sync_failed` should not appear after a staging
   sign-in.

---

## Release Freeze classification

**Change:** `.env.*.example` templates, `.gitignore` update, `check-env.mjs`,
and the `config.ts` RevenueCat variable-name fix.

- **Classification:** Accepted — infrastructure + confirmed bug fix.
- **Reason:** No environment templates existed; no pre-build validation
  existed; the config check was validating variable names that do not exist.
- **Risk:** Minimal. The templates and script are new files nothing imports.
  The `config.ts` change touches a `__DEV__`-guarded warning list only — it
  cannot alter production behaviour.
- **Rollback:** Delete the new files; revert two strings in `config.ts`.
- **Expected benefit:** Environment separation becomes executable rather than
  aspirational; a production build missing Sentry or the backend URL is caught
  before it ships instead of failing silently in users' hands.
