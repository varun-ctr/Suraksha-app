# 6. Production Monitoring

## Coverage matrix — verified against actual telemetry files

50 distinct client events across seven modules in `core/analytics/`, plus
backend structured logging and alerting.

| Signal | Covered | Mechanism |
|---|---|---|
| App launch | ✅ | `app_launch`, `startup_complete`, `navigation_ready` (`startupTelemetry.ts`) |
| Startup failure | ✅ | `startup_failure` + `crash_before_render` via an `ErrorUtils` global handler installed *before* React mounts |
| Login | ✅ | `sign_in_attempt/success/failure` with stable `errorCode` (`authTelemetry.ts`) |
| Logout | ✅ | `sign_out` |
| OTP | ✅ | `otp_requested`, `otp_request_failed`, `otp_verified`, `otp_verify_failed` |
| SOS | ✅ | 11 events (`sosTelemetry.ts`), incl. `sos_db_write_failed`, `sos_db_retry`, `sos_alert_dispatch_failed` |
| Journey | ✅ | 8 events (`journeyTelemetry.ts`), incl. `journey_expired`, `journey_escalated`, `journey_db_write_failed` |
| **Location** | ✅ **new** | `location_permission_denied`, `location_fetch_failed`, `location_reverse_geocode_failed` (`locationTelemetry.ts`, added in the TestFlight phase) |
| **Notification delivery** | ✅ **new** | 6 events incl. `notification_schedule_failed` (`notificationTelemetry.ts`, added in the TestFlight phase) |
| Crash | ✅ | Sentry SDK auto-capture + `ErrorBoundary` → `reportError` + the pre-render handler |
| API failure | ⚠️ **Partial** | Backend logs every request via `pino-http` and reports 5xx via `captureError`; the **mobile client has no per-request failure/latency telemetry** |
| Payment | ⚠️ **Partial** | No client-side purchase telemetry module exists. Failures surface as a generic toast. RevenueCat's own dashboard is the system of record. |
| Subscription | ⚠️ **Partial** | Same. The backend webhook writes `profiles.is_premium`; failures there are logged via `captureError`. |
| Edge Function failures | ❌ **Not covered** | See below — the Edge Function is not scheduled at all |
| Background task failures | ⚠️ **Partial** | Journey/SOS recovery events cover the outcomes; there is no telemetry for the background *location task* itself failing to run |
| Performance monitoring | ❌ **Disabled** | `tracesSampleRate: 0` (`crashReporting.ts`) — errors and breadcrumbs only, no APM |

## PII posture — verified

Every telemetry module emits a **closed enum of event names** and, at most,
numeric fields (`durationMs`, `durationSec`, `attempts`) or a closed-vocabulary
`reason`/`errorCode`. No coordinates, addresses, contact details, push tokens,
or user identifiers.

The location module is the one where this could plausibly have gone wrong, and
its header states the constraint explicitly: a location-failure event that
carried a location would defeat the purpose of the feature it observes.

`scrubSentryEvent` (8 unit tests) is a second layer over raw exceptions —
stripping emails, bearer tokens, phone numbers, and GPS-precision decimals from
`Sentry.captureException` payloads, which have no structural PII guarantee.

## Backend monitoring

- `pino-http` request logging on every request, redacting `authorization` /
  `cookie` / `set-cookie` headers.
- Global error middleware → `captureError` → structured log with `alert: true`,
  plus Sentry forwarding when `SENTRY_DSN` is set.
- A distinct `captureAlert(kind, context)` channel wired at the points that
  actually matter: `sos_idempotency_read_failed`, `sos_idempotency_write_failed`,
  `sos_delivery_failure`, `community_report_spam_signal`,
  `rate_limit_fail_open`.

The two-layer design (structured logs work with no Sentry account; Sentry is
additive) is deliberate and documented in `errorReporting.ts`.

## Gaps that matter operationally

### 1. Everything is silently conditional on a DSN

Every telemetry module opens with `if (!dsn) return;`. A production build
without `EXPO_PUBLIC_SENTRY_DSN` is not partially observable — it is **entirely
blind, with no warning**. Nothing logs, nothing fails, nothing indicates the app
is unmonitored. This is the single highest-consequence monitoring risk and it is
a *build configuration* mistake, not a code defect.

**Mitigation (process):** verify Sentry is receiving events from a real build
before distribution. It is on the go-live checklist (`09-Release-Operations.md`).

### 2. The scheduled Edge Function is not scheduled

`migrations/009_retention_and_background_jobs.sql` creates
`get_overdue_journeys()` and its comments state it must be wired to a Supabase
Scheduled Edge Function (`supabase/functions/journey-deadline-check`, which
exists in the repo) at `* * * * *`. **Nothing in the repository performs that
scheduling.**

If it is not configured in the Supabase dashboard, server-side journey-overdue
escalation does not run at all. The client-side wall-clock escalation still
works, so this is not a total failure of the feature — but the server-side
backstop that covers "app was killed and never relaunched" is absent. No
telemetry would report this, because a job that was never scheduled emits
nothing.

**Requires platform access to verify and fix.** Treat as unverified until
someone confirms it in the Supabase dashboard.

### 3. pg_cron cleanup may silently never run

`003_cleanup_jobs.sql` schedules `cleanup_expired_operational_rows()` every 15
minutes — wrapped in an exception handler that **skips scheduling if pg_cron is
unavailable**. If the extension was never enabled, the migration succeeded and
the job does not exist. `rate_limit_counters` and `sos_idempotency_cache` are
write-hot tables that then grow unbounded.

Same class of problem: silent, unverifiable from the repo, requires dashboard
access.

### 4. No alerting configuration exists in the repository

Sentry alert rules live in the Sentry SaaS dashboard. Nothing in this codebase
can confirm whether crash-spike, SOS-failure, or error-rate alerting is
configured. **Capture without alerting only helps if a human happens to look.**

Recommended alert rules (platform configuration):

| Alert | Condition | Why |
|---|---|---|
| SOS write failure spike | `sos_db_write_failed` above baseline | Emergencies not reaching the backend |
| SOS dispatch failure | `sos_alert_dispatch_failed` any occurrence | Alerts not reaching contacts |
| Journey escalation failure | `journey_db_write_failed` above baseline | Safety workflow degraded |
| `rate_limit_fail_open` | any occurrence | All abuse/cost protection is off (see `10-Infrastructure-Security.md`) |
| `sos_idempotency_write_failed` | any occurrence | Duplicate emergency SMS possible |
| Crash-free sessions | below 99% | Standard health signal |
| Notification schedule failure | `notification_schedule_failed` | Journey-overdue backstop is gone |

### 5. No uptime monitoring

`/healthz` and `/ready` endpoints exist and are unauthenticated — ready for an
external monitor. **No monitor is configured in this repository**, and none
could be: uptime checks are an external service. A backend outage would
currently be detected by users, not by operators.

## Release Freeze classification

No monitoring code was changed this phase. The two gaps closed in the previous
phase (location, notification) are already logged in
`docs/release-freeze/CHANGELOG.md`.

- **Rejected:** adding client-side API-failure/latency telemetry. It is a real
  gap, but designing the payload shape (a URL path can carry identifiers) needs
  its own review to preserve the PII guarantee. Not a bolt-on.
- **Rejected:** enabling `tracesSampleRate`. Performance monitoring changes
  runtime behavior and sampling cost; not freeze-appropriate.
- **Deferred to platform:** all alert rules, the Edge Function schedule, pg_cron
  verification, and uptime monitoring.
