# 6. Monitoring & Alerting

> Telemetry coverage is enumerated in `docs/devops/06-Monitoring.md` (50 events
> across 7 modules, PII-free by construction). **New here:** concrete alert
> thresholds and routing.

## Coverage recap

| Signal | Covered | Notes |
|---|---|---|
| Crash rate | ✅ | Sentry auto-capture + `ErrorBoundary` + pre-render `ErrorUtils` handler |
| App startup | ✅ | `app_launch`, `startup_complete`, `startup_failure`, `crash_before_render` |
| Authentication | ✅ | 19 events with stable `errorCode` |
| SOS activation | ✅ | `sos_triggered`, `sos_cancelled_*` |
| SOS delivery | ✅ | `sos_alert_dispatch_start/success/failed`, `sos_db_write_failed`, `sos_db_retry` |
| Journey expiry | ✅ | `journey_expired`, `journey_escalated`, `journey_recovery` |
| Background location | ⚠️ **Partial** | Outcomes covered; no telemetry for the background *task itself* failing to run |
| Notification delivery | ✅ | 6 events incl. `notification_schedule_failed` |
| Backend health | ✅ | `pino-http` + `captureError` + `captureAlert` |
| Edge Functions | ❌ | Not scheduled — nothing to monitor yet |
| Database health | ⚠️ | Platform-side only |
| API latency | ❌ | No client-side latency telemetry; `tracesSampleRate: 0` disables APM |
| Payment / subscription | ⚠️ **Partial** | No client purchase telemetry; RevenueCat dashboard is the system of record |
| Maps failures | ⚠️ **Partial** | Backend 503s only |
| AI failures | ⚠️ **Partial** | Backend 503s only |

**The precondition that governs all of it:** every telemetry module opens with
`if (!dsn) return;`. A production build without `EXPO_PUBLIC_SENTRY_DSN` is
entirely blind, silently, with nothing warning. Verify Sentry is receiving
events from a real build before any release.

---

## Alert thresholds

Tuned to be actionable. An alert nobody can act on trains people to ignore
alerts — which is worse than not having it.

### P1 — page immediately, 24/7

| Alert | Condition | Why this threshold |
|---|---|---|
| **SOS dispatch failure** | `sos_alert_dispatch_failed` ≥ 1 in 5 min | Zero tolerance. One failed emergency alert is an incident. |
| **SOS write failure sustained** | `sos_db_write_failed` ≥ 5 in 10 min **without** matching `sos_db_write_success` | Single failures are expected (the retry loop handles them). Sustained failure with no successes means the retry is not converging. |
| **`rate_limit_fail_open`** | ≥ 1 in 5 min | All abuse protection *and* SOS deduplication are off. Uncapped Twilio/Resend/OpenAI spend, plus possible duplicate emergency SMS. Often signals a deploy missing the service-role key — silent otherwise. |
| **`sos_idempotency_write_failed`** | ≥ 1 in 5 min | Duplicate emergency SMS to real contacts become possible. |
| **Crash-free sessions** | < 95% over 15 min | Roughly 1 in 20 sessions crashing. |
| **Backend down** | `/healthz` failing 3 consecutive checks | Requires the uptime monitor that does not yet exist. |
| **`crash_before_render`** | ≥ 3 in 10 min | The blank-white-screen class — app is unusable and SOS unreachable. |

### P2 — notify during business hours

| Alert | Condition |
|---|---|
| Crash-free sessions | < 99% over 1 hour |
| `startup_failure` | ≥ 10 in 30 min |
| `sign_in_failure` / `otp_verify_failed` | > 3× the 7-day baseline over 30 min |
| Backend 5xx rate | > 2% of requests over 15 min |
| `notification_schedule_failed` | ≥ 5 in 1 hour (journey-overdue backstop failing) |
| `journey_db_write_failed` | ≥ 5 in 30 min |
| `location_fetch_failed` | > 20% of location attempts over 1 hour — denials are normal, *fetch* failures are not |
| `community_report_spam_signal` | ≥ 10 in 1 hour |

### P3 — daily digest

Elevated `location_permission_denied` (a UX signal, not a fault);
`notification_token_sync_failed`; `community_report_rate_limited`;
`sos_recovery_stale`; dependency-audit output.

### Cost alerts — platform-side, easy to forget

| Alert | Condition | Why |
|---|---|---|
| Twilio spend | > 2× daily average | N messages per SOS; the first symptom of abuse |
| OpenAI spend | > 2× daily average | `/sakhi/chat` does not enforce auth |
| Resend volume | > 2× daily average | OTP abuse |
| Google Places | > 80% of quota | Map degradation follows quota exhaustion |

These matter disproportionately here because **rate limiting fails open**: a
Supabase incident is simultaneously a billing incident, and the spend alert may
fire before anyone notices the cause.

---

## Alert routing

| Severity | Channel | Hours | Ack target |
|---|---|---|---|
| P1 | Phone/push page → on-call | 24/7 | 5 min |
| P2 | Team chat with @mention | Business hours | 4 hours |
| P3 | Daily digest email | — | Next working day |
| Cost | Chat + email to owner | Business hours | 1 business day |

**Escalation:** P1 unacknowledged after 15 min → secondary on-call; after
30 min → engineering lead. Full matrix in `09-Incident-Response.md`.

**Routing hygiene that matters for this app specifically:** every P1 above is
either an emergency-delivery failure or a fail-open condition. Route them to a
channel that wakes someone. Routing SOS dispatch failures to a chat channel
nobody reads overnight is equivalent to not monitoring them.

---

## Gaps that block full alerting

| Gap | Type |
|---|---|
| **No alert rules configured** — Sentry rules live in the dashboard; nothing in this repo can confirm any exist | Platform |
| **No uptime monitor** on `/healthz` — a backend outage is currently detected by users, not operators | Platform |
| **No Sentry environment tagging** — staging noise will pollute production alerting once staging exists | Platform (one-line init change) |
| No API latency telemetry | Code, post-freeze |
| No client purchase telemetry | Code, post-freeze |
| Edge Function not scheduled, so unmonitored | Platform |

## Release Freeze classification

No monitoring code was changed. The two telemetry gaps closed previously
(location, notification) are logged in `docs/release-freeze/CHANGELOG.md`.

- **Rejected:** client-side API latency/failure telemetry — payload design needs
  its own PII review (a URL path can carry identifiers); not a bolt-on.
- **Rejected:** enabling `tracesSampleRate` — changes runtime behaviour and cost.
- **Deferred to platform:** every alert rule above, uptime monitoring, Sentry
  environment tagging.
