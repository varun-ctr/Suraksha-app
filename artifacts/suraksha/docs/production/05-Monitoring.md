# 5. Monitoring

## Implemented this phase: Sentry environment, release, and dist tagging

`core/analytics/crashReporting.ts` now sends three fields it previously did not.

```ts
Sentry.init({
  dsn,
  environment: resolveEnvironment(),   // NEW
  release,                             // NEW — com.sakhisuraksha.app@1.0.0+1
  dist,                                // NEW — build number
  tracesSampleRate: 0,
  sendDefaultPii: false,
  beforeSend, beforeBreadcrumb,        // PII scrubbing, unchanged
});
```

**Why this was the highest-value monitoring change available.** Without
`release`, every crash from every version lands in one undifferentiated bucket,
and *"did the last release cause this?"* — the first question asked in any
incident — is unanswerable. Without `environment`, staging noise and production
signal are indistinguishable, which makes production alert rules untrustworthy
the moment a staging environment exists.

**Environment resolution** reads `EXPO_PUBLIC_ENVIRONMENT`, falling back to
`__DEV__ ? "development" : "production"`. The fallback direction is deliberate:
an unlabelled local build is tagged `development`, so the failure mode is a
mislabelled dev event rather than a missed production one.

**Release format** is `<bundleId>@<version>+<build>`, Sentry's convention, read
from `Constants.expoConfig`. `dist` is sent separately so two builds of the same
marketing version stay distinguishable. All fields are optional-chained and the
whole init remains inside the existing try/catch — a missing `expoConfig` cannot
crash startup.

**Unchanged:** `tracesSampleRate: 0`, `sendDefaultPii: false`, and both scrubber
hooks. This adds metadata; it does not widen what is collected.

## Source maps — not configured, and the exact steps

Without source maps, a production stack trace shows minified frames and is close
to useless.

Sentry's Expo integration uploads them at build time via
`@sentry/react-native/expo`, which requires:

1. `SENTRY_AUTH_TOKEN`, `SENTRY_ORG`, `SENTRY_PROJECT` available to the build.
2. Adding the Sentry Expo config plugin to `app.config.ts`.

**Not implemented.** Both steps require an auth token that does not exist, and
step 2 modifies the build pipeline — which cannot be validated without running a
real EAS build. Adding an unvalidated build plugin under freeze risks breaking
builds to fix readability of traces that do not yet exist.

```jsonc
// app.config.ts — add once SENTRY_AUTH_TOKEN exists
plugins: [
  ["@sentry/react-native/expo", {
    organization: process.env.SENTRY_ORG,
    project: process.env.SENTRY_PROJECT
  }]
]
```

Now that `release`/`dist` are set, uploaded maps will associate correctly — that
ordering matters and is why the tagging came first.

## Telemetry coverage

50 events across 7 modules, all PII-free by construction (closed event-name
enums; numeric or closed-vocabulary payloads only). Full enumeration in
`docs/devops/06-Monitoring.md`; not restated.

| Signal | Status |
|---|---|
| Crash rate | ✅ Sentry auto-capture + `ErrorBoundary` + pre-render `ErrorUtils` handler |
| App startup | ✅ 6 events |
| Authentication | ✅ 19 events with stable `errorCode` |
| SOS activation + delivery | ✅ 11 events |
| Journey | ✅ 8 events |
| Location | ✅ 3 events |
| Notifications | ✅ 6 events |
| Backend | ✅ `pino-http` + `captureError` + `captureAlert` |
| API latency | ❌ Client-side latency not instrumented |
| Payments/subscriptions | ⚠️ No client telemetry; RevenueCat dashboard is the record |
| Performance (APM) | ❌ `tracesSampleRate: 0` |
| Edge Functions | ❌ Not scheduled, so nothing to monitor |

**The precondition governing all of it:** every module opens with
`if (!dsn) return;`. A build without `EXPO_PUBLIC_SENTRY_DSN` is entirely blind,
silently. `check-env.mjs` now makes that a blocking failure for production
builds (`01-Environment-Setup.md`) — previously nothing caught it.

## Dashboards

Sentry dashboards are created in the UI and **cannot be defined in this
repository.** These are the exact queries to build them from.

### 1. Crash rate
- Widget: Crash-free session rate, `environment:production`, 24h
- Widget: Issues by release — **now possible for the first time**, since
  `release` is set
- Widget: `crash_before_render` breadcrumb count (module-eval failures —
  the blank-white-screen class)

### 2. SOS failures — the most important dashboard
- `sos_db_write_failed` vs `sos_db_write_success` over time
- `sos_db_retry` count (sustained retries without successes = not converging)
- `sos_alert_dispatch_failed` — **should be flat zero**
- Backend `captureAlert` events: `sos_delivery_failure`,
  `sos_idempotency_write_failed`

### 3. Journey failures
- `journey_expired` vs `journey_escalated` ratio
- `journey_db_write_failed`
- `journey_recovery` with `recoveryOutcome:expired` (app killed while overdue)
- `notification_schedule_failed` — the overdue backstop failing

### 4. Authentication failures
- `sign_in_failure` / `sign_up_failure` / `social_sign_in_failure` by
  `errorCode`
- `otp_request_failed` / `otp_verify_failed`
- `account_delete_failure` with `errorCode:requires_recent_login` (known UX gap)

### 5. Backend failures
- 5xx rate from `pino-http`
- `captureError` volume by route
- `rate_limit_fail_open` — **any occurrence means all abuse protection and SOS
  deduplication are off**
- `/healthz` uptime (requires the external monitor that does not yet exist)

### 6. Payment failures
- RevenueCat dashboard is the system of record
- Backend: `revenuecat-webhook` non-2xx
- Gap: no client-side purchase telemetry

### 7. Notification failures
- `notification_permission_denied` (UX signal, not a fault)
- `notification_token_unavailable` / `notification_token_sync_failed`
- `notification_schedule_failed` (safety-relevant — journey backstop)
- `notification_deregister_failed` (former user's device still a delivery target)

## Release Freeze classification

**Change:** `crashReporting.ts` — added `environment`, `release`, `dist`.

- **Classification:** Accepted — observability improvement.
- **Reason:** Crashes could not be attributed to a release, and staging events
  would have been indistinguishable from production once staging exists.
- **Risk:** Low. Additive metadata inside the existing `if (!dsn)` guard and
  try/catch. All reads optional-chained. No change to what data is collected or
  to the PII scrubbers.
- **Regression risk:** None. Sentry ignores unknown/undefined config fields, and
  the whole path already no-ops without a DSN.
- **Rollback:** Revert the file — three fields and two helper functions.
- **Expected benefit:** Per-release crash attribution; environment separation of
  alerts; correct association for source maps once they are uploaded.

**Rejected:** enabling `tracesSampleRate` (changes runtime behaviour and cost);
adding the Sentry build plugin (needs an auth token and a real build to
validate); client-side API-latency telemetry (payload design needs its own PII
review — a URL path can carry identifiers).
