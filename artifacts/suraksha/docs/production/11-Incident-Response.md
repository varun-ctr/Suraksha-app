# 11. Incident Response

> The full framework — severity matrix, escalation matrix, on-call checklist,
> incident timeline, postmortem, and communication templates — is in
> `docs/operations/09-Incident-Response.md` and is **not duplicated here**.
> This document is the quick-reference card and records what changed this phase.

## The first question, always

> **Can users still trigger and cancel an SOS?**

SOS activation, countdown, and cancellation are entirely client-local — no
network, no location required. If the app launches, they work.

This single question determines severity, the runbook, and what you tell users.
Most "outages" in this system do not touch the emergency path.

| Situation | Severity | Because |
|---|---|---|
| App crashes on launch | **1** | Local SOS is unreachable — the app's core purpose fails |
| SOS cannot trigger or cancel | **1** | Same |
| `sos_alert_dispatch_failed` | **1** | Emergency alerts not reaching contacts |
| Backend down, app launches | **2** | SOS works locally; manual contact buttons available |
| Sign-in broken | **2** | Existing sessions unaffected |
| Maps / Sakhi down | **3** | No safety impact |

Getting the Sev 1/2 line wrong is costly in both directions: panic over a
backend outage that does not affect emergencies, or under-response to a
crash-on-launch that does.

## Quick reference

| Incident | Runbook |
|---|---|
| Production outage | `docs/devops/07-Runbooks.md` §7.1 |
| Backend outage | §7.2 |
| Supabase outage | §7.3 |
| Firebase outage | §7.4 |
| Maps outage | §7.5 |
| RevenueCat outage | §7.6 |
| Notification outage | §7.7 |
| Apple outage | §7.8 |
| Emergency rollback | §7.9 + `08-Rollback.md` |
| Hotfix | §7.10 + `08-Rollback.md` |
| OpenAI outage / quota | `docs/operations/07-Runbooks.md` §7.11 |
| Database corruption | §7.12 + `07-Backups.md` |
| Credential leak | §7.13 + `04-Secrets.md` |
| High crash rate | §7.14 |

## What changed this phase

**Release tagging in Sentry** (`05-Monitoring.md`) materially improves incident
response. Previously, "did the last release cause this?" — the first diagnostic
question in almost every incident — was unanswerable, because every crash from
every version landed in one bucket. Sentry's issues-by-release view now works.

**Environment tagging** means production alerts stop being polluted by staging
noise once staging exists, so a P1 page can be trusted.

**`scripts/check-env.mjs`** removes a class of incident entirely: a production
build shipping without a Sentry DSN (silently unmonitored) or without a backend
URL (silently inert). Both previously shipped, installed, launched, and
misbehaved with nothing warning.

## Standing gaps that shape incident response

| Gap | Consequence during an incident |
|---|---|
| **No alerting configured** | Detection depends on a human looking, or a user reporting. "Page on-call" is aspirational. |
| **OTA inert** | No fast rollback. Two of four rollback decision-tree branches end at "roll forward, hours to days." |
| **No git tags** | Step 4 of emergency rollback — identify what shipped — is manual archaeology. |
| **No audit logging** | After a credential leak, establishing what was accessed is not possible from application data. |
| **No user-communication channel** | No way to tell users emergency features still work when something else breaks. |
| **Single environment** | Cannot reproduce a production issue without touching production. |

## Communication rules for a safety app

- State emergency-feature status in **every** message, including when
  unaffected. Silence reads as "affected."
- **Never say "the app is down" when SOS still works locally.** A user who
  believes SOS is unavailable may not attempt it when they need it. This is the
  single most consequential communication rule in this document.
- Never speculate about cause before it is established.

Templates: `docs/operations/09-Incident-Response.md`.

## Release Freeze classification

No incident-response code change. The enabling improvements (release and
environment tagging) are classified in `05-Monitoring.md`.

**Deferred to platform:** paging/on-call tooling; a status page or equivalent
user-communication channel.
