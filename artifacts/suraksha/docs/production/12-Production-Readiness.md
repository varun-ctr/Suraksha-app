# 12. Production Readiness

## What was implemented in this repository

Unlike the two prior phases (audits), this phase was asked to *build*. It did.

| # | Artifact | Type | Verified |
|---|---|---|---|
| 1 | `.env.development.example` / `.env.staging.example` / `.env.production.example` | Config templates | ✅ Committed; values documented, never present |
| 2 | `.gitignore` — allow `.env.*.example` | Config | ✅ |
| 3 | `scripts/check-env.mjs` | Tooling | ✅ Tested across 4 cases |
| 4 | Sentry `environment` / `release` / `dist` tagging | **Code** | ✅ tsc clean |
| 5 | `config.ts` RevenueCat variable-name fix | **Code — bug fix** | ✅ tsc clean |
| 6 | CI: web-export artifact upload | CI | ✅ |
| 7 | CI: Gitleaks secret scanning (report-only) | CI | ✅ |
| 8 | `.github/workflows/release-validation.yml` | CI | ✅ YAML validated |
| 9 | `docs/production/` — 12 documents | Docs | ✅ |

### The two code changes, and why each was justified

**Sentry release + environment tagging.** Without `release`, every crash from
every version landed in one bucket and *"did the last release cause this?"* —
the first question in any incident — was unanswerable. Without `environment`,
staging noise would be indistinguishable from production signal the moment
staging exists. This was flagged as the best value-per-effort monitoring change
across the two prior phases; the brief explicitly asked for it. Additive
metadata inside the existing `if (!dsn)` guard and try/catch; no change to what
data is collected or to the PII scrubbers.

**RevenueCat variable-name fix — a genuine bug.** `config.ts` validated
`EXPO_PUBLIC_REVENUECAT_IOS_KEY` / `..._ANDROID_KEY`. Those exist nowhere:
`purchasesService.ts` reads `..._IOS_API_KEY` / `..._ANDROID_API_KEY`, which is
also what `.replit` sets. The check therefore always warned about two unused
variables and never warned when the real keys were missing — the only case it
existed to catch. The whole block is `__DEV__`-guarded, so the fix cannot affect
production behaviour.

### What was deliberately NOT rebuilt

Task 1 asked for a typed environment loader with validation and fail-fast.
**It already exists** — `core/config/config.ts` provides `validateConfig()`,
`assertConfig()`, a REQUIRED/RECOMMENDED split, and placeholder detection.
Building a second one would be the unnecessary refactoring the brief forbids and
would create two competing definitions of "configured." `check-env.mjs`
complements it at build time rather than replacing it at runtime.

## Platform tasks remaining

Grouped by console, as requested. **None of these could be performed here.**

### Expo / EAS
1. **`eas init`** — writes a real `easProjectId`. This single command restores
   OTA delivery *and* the fast rollback path. **Highest value-per-effort item in
   the entire project.**
2. `eas secret:create` for `EXPO_PUBLIC_SENTRY_DSN`, Maps key, RevenueCat keys
3. Add `env` blocks per build profile once staging exists
4. Verify iOS Distribution certificate and provisioning profile; record expiry
5. Register the App Store Connect API key
6. Run a real build and read the minimum OS versions off it — still unknown

### Apple
1. Obtain `ascAppId` (App Store Connect → App Information → Apple ID)
2. Obtain `appleTeamId` (developer.apple.com → Membership)
3. Create an App Store Connect API key
4. Upload the APNs `.p8` to each Firebase project
5. Prepare Beta App Review notes — demo account credentials and a background-
   location justification are both mandatory (`docs/testflight/`)
6. Record certificate expiry with a 30-day reminder

### Firebase
1. Create `suraksha-staging`; enable Email/Password, Google, Apple
2. Register iOS/Android apps with the same bundle ID
3. Generate a staging service-account JSON
4. Upload APNs keys to both projects — push tokens are project-scoped
5. Schedule a periodic Auth user export
6. Confirm MFA on all console accounts

### Supabase
1. Create `suraksha-staging`
2. **Enable `pg_cron` BEFORE running migrations** — `003` silently skips
   scheduling if it is absent, leaving no cleanup job and unbounded growth
3. `pnpm migrate`, then `verify_backend_hardening.sql`
4. Schedule the `journey-deadline-check` Edge Function at `* * * * *` — nothing
   in the repo does this
5. **Apply RLS to `app_users` and `journey_escalations`** (SQL in
   `docs/devops/10-Infrastructure-Security.md`) — not applied here because it is
   untestable without a database
6. Confirm backup tier; enable PITR; **rehearse one restore**
7. Add an index supporting `get_overdue_journeys()` (runs every 60s, unindexed)

### RevenueCat
1. Confirm the entitlement identifier matches `"Suraksha Pro"` (legacy `"pro"`)
2. Point the staging webhook at the staging backend
3. Use distinct `REVENUECAT_WEBHOOK_SECRET` per environment
4. Verify sandbox purchase and restore on a real device

### Sentry
1. Configure alert rules per `06-Alerts.md`; scope to `environment:production`
2. **Test each P1 rule by firing it** — an untested rule is an assumption
3. Configure a notification integration that reaches a phone
4. Create `SENTRY_AUTH_TOKEN` and enable source-map upload
5. Build the seven dashboards in `05-Monitoring.md`

### GitHub
1. Branch protection on `main`: require CI, require one review, no force-push
2. A `production` Environment with a required reviewer
3. Enable native push protection / secret scanning
4. Promote the Gitleaks and dependency-audit jobs to blocking once their
   underlying conditions clear

### Google Cloud
1. Separate Maps/Places keys per environment
2. Restrict by bundle ID / package+SHA-1 / IP
3. Quota alerts at 80%

### Third-party cost controls
Hard spend caps on OpenAI, Twilio, and Resend. These matter more than usual
here: rate limiting **fails open**, so a Supabase incident is simultaneously a
billing incident.

## Manual validation remaining

1. Restore drill → produces the first real RTO/RPO
2. Production dry run (`docs/operations/11-Dry-Run.md`) — blocked on staging +
   `eas init`
3. First execution of the Maestro `safe` suite
4. Device matrix on the minimum pool
5. Real sandbox purchase and restore
6. Apple/Google Sign In on physical devices
7. 4-hour backgrounded journey soak test
8. End-to-end alert test — break something, confirm a phone rings

## Would I certify Infrastructure for Launch?

**Not yet — but the gap is materially smaller than it was at the start of this
phase, and it is now entirely platform work.**

What changed: environment separation is executable rather than aspirational
(templates + validation + tested tooling); a production build missing Sentry or
the backend URL is now caught before it ships instead of failing silently in
users' hands; crashes can be attributed to a release; credential leaks are
surfaced at push time; and unresolved submission-blocking placeholders fail a
release-validation run.

What still blocks launch — five items, none of them application code:

1. **No staging environment.** Every SOS test writes to the table that would
   hold real emergencies.
2. **No functioning rollback.** OTA is inert *and* no prior build exists to
   re-promote. A bad first release means hours-to-days of exposure in an app
   people rely on during emergencies.
3. **No alerting.** 50 telemetry events emit and nothing watches them. Failures
   would be reported by users, not detected by operators.
4. **Backups unverified.** PITR may not be enabled; no restore has ever been
   rehearsed. Data loss may be unrecoverable.
5. **`journey_escalations` has no RLS** — a record of which users had a safety
   escalation.

Items 1–4 are console configuration. Item 5 is one short migration a DBA can
apply and verify with the harness already in the repository.

**What I would certify today:** continued internal TestFlight distribution, with
testers explicitly told they are exercising production data and that a bad build
cannot be rolled back quickly.

**For public launch,** the go/no-go list in `09-Launch-Checklist.md` is the
authority. Clear those five and I would certify without reservation — the
application side has been ready for several phases; this is days of platform
work, not months of engineering.

## Verification performed for this pass

`npx tsc -p tsconfig.json --noEmit`: 0 errors. `pnpm --filter
@workspace/suraksha run lint`: 0 errors (9 pre-existing warnings, unchanged).
`pnpm run test`: 100/100 passing. `npx madge --circular`: clean across 217
files. `npx expo export --platform web`: builds clean.

`scripts/check-env.mjs`: exercised across complete-production (pass),
placeholder + environment-mismatch (fail, both reported), missing Sentry DSN in
production (fail), and the same file as staging (pass with warning).

Both workflow files validated for YAML structure. **Neither has been executed —
they run on GitHub, not here.** `release-validation.yml` in particular is
untested against a real runner; expect first-run adjustments.
