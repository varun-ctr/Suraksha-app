# 6. Operational Alerts

**Every policy below requires platform configuration.** Sentry alert rules live
in the Sentry dashboard, uptime checks in an external service — neither can be
defined in this repository. Nothing here is implemented; nothing here should be
marked verified until configured and tested by firing one.

All rules assume `environment:production`, which became possible this phase
(`05-Monitoring.md`).

---

## P1 — page immediately, 24/7

### Crash spike
| | |
|---|---|
| Condition | Crash-free sessions < 95% over 15 min, `environment:production` |
| Rationale | ~1 in 20 sessions crashing |
| Route | Page on-call |
| Runbook | `docs/operations/07-Runbooks.md` §7.14 |

Companion: `crash_before_render` ≥ 3 in 10 min. That breadcrumb means failure at
module-eval time — before React mounts, before `ErrorBoundary` can catch
anything. The app is unusable, which means **local SOS is unreachable**. This is
the most serious failure mode this app has.

### SOS delivery failure
| | |
|---|---|
| Condition | `sos_alert_dispatch_failed` ≥ 1 in 5 min |
| Rationale | **Zero tolerance.** One failed emergency alert is an incident. |
| Route | Page on-call |

### SOS write failure sustained
| | |
|---|---|
| Condition | `sos_db_write_failed` ≥ 5 in 10 min **with no** `sos_db_write_success` |
| Rationale | Single failures are expected and handled by the 15s retry. Sustained failure with zero successes means the retry is not converging. |
| Route | Page on-call |

### Database unavailable / fail-open
| | |
|---|---|
| Condition | `rate_limit_fail_open` ≥ 1 in 5 min |
| Rationale | **All rate limiting AND SOS deduplication are off.** Uncapped Twilio/Resend/OpenAI spend plus possible duplicate emergency SMS. Often signals a deploy missing the service-role key — otherwise completely silent. |
| Route | Page on-call |

Companion: `sos_idempotency_write_failed` ≥ 1 in 5 min.

**This is the alert most likely to be under-prioritised and should not be.** It
looks like an infrastructure nag; it is simultaneously a billing incident and a
safety incident.

### Backend down
| | |
|---|---|
| Condition | `/healthz` fails 3 consecutive checks (60s interval) |
| Route | Page on-call |
| Blocker | **No uptime monitor exists.** A backend outage is currently detected by users, not operators. |

---

## P2 — notify during business hours

| Alert | Condition |
|---|---|
| Crash rate elevated | Crash-free < 99% over 1 hour |
| Startup failures | `startup_failure` ≥ 10 in 30 min |
| Authentication failures | `sign_in_failure` or `otp_verify_failed` > 3× the 7-day baseline over 30 min |
| API failure rate | Backend 5xx > 2% of requests over 15 min |
| Notification failures | `notification_schedule_failed` ≥ 5 in 1 hour — the journey-overdue backstop |
| Journey failures | `journey_db_write_failed` ≥ 5 in 30 min |
| Background tracking | `location_fetch_failed` > 20% of location attempts over 1 hour. **Denials are normal; fetch failures are not** — do not alert on `location_permission_denied`. |
| Payment failures | RevenueCat webhook non-2xx ≥ 5 in 1 hour |
| Edge Function failure | Invocation errors ≥ 3 in 15 min — **not applicable until the function is actually scheduled** |
| Abuse signal | `community_report_spam_signal` ≥ 10 in 1 hour |

---

## P3 — daily digest

`location_permission_denied` trend (UX signal); `notification_token_sync_failed`;
`community_report_rate_limited`; `sos_recovery_stale`; dependency-audit output;
`notification_deregister_failed`.

---

## Cost alerts — platform-side, easily forgotten

| Alert | Condition | Why it matters here |
|---|---|---|
| Twilio spend | > 2× daily average | N messages per SOS; first symptom of abuse |
| OpenAI spend | > 2× daily average | `/sakhi/chat` does not enforce auth; per-process limiter |
| Resend volume | > 2× daily average | OTP abuse |
| Google Places | > 80% of quota | Map degradation follows exhaustion |

These matter disproportionately because rate limiting **fails open**: a Supabase
incident is also a billing incident, and the spend alert may fire before anyone
identifies the cause.

---

## Routing

| Severity | Channel | Hours | Ack target |
|---|---|---|---|
| P1 | Phone/push page → on-call | 24/7 | 5 min |
| P2 | Team chat, @mention | Business hours | 4 h |
| P3 | Daily digest email | — | Next working day |
| Cost | Chat + email to owner | Business hours | 1 business day |

**Escalation:** P1 unacknowledged after 15 min → secondary; after 30 min →
engineering lead. Full matrix in `11-Incident-Response.md`.

**Routing hygiene specific to this app:** every P1 above is either an
emergency-delivery failure or a fail-open condition. Route them somewhere that
wakes a human. Sending SOS dispatch failures to a chat channel nobody reads
overnight is equivalent to not monitoring them at all.

---

## Configuration steps (require platform access)

### Sentry
1. Settings → Alerts → Create Alert Rule.
2. Scope every production rule to `environment:production` — possible only now
   that environment tagging ships.
3. Configure a notification integration that reaches a phone for P1.
4. **Test each P1 rule by deliberately triggering it.** An untested alert rule
   is an assumption.

### Uptime
1. Any external monitor (Better Uptime, Pingdom, UptimeRobot).
2. `GET https://<backend>/healthz`, 60s interval, alert after 3 failures.
3. Optionally also `GET /ready` — but note it returns HTTP 200 unconditionally,
   so status-code-only checks cannot detect a mis-provisioned instance. Use
   `scripts/verify-deployment.sh` for that (`docs/operations/02-Deployment.md`).

### Cost
Twilio, OpenAI, Resend, and Google Cloud each support native billing alerts.
Set hard spend caps where available, not just notifications.

## Release Freeze classification

No alert was configured — all require platform access. The enabling code change
(environment tagging) is recorded in `05-Monitoring.md`.
