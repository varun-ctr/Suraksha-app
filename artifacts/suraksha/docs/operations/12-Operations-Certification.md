# 12. Production Operations Certification

## Scope and method

This phase focused exclusively on production infrastructure. It **overlaps
Phase 10 (DevOps) substantially**; rather than restate that audit, each document
here cross-references `docs/devops/` and adds only what was genuinely missing:
the environment migration plan, the rollback decision tree and validation
checklist, alert thresholds and routing, four additional runbooks, release and
rollback approval checklists, a complete incident-management framework, and a
production dry-run design.

No Supabase, Firebase, Expo, Apple, Google, RevenueCat, or Sentry console access
existed. Every item depending on one is marked **requires platform access** and
is *not* marked verified.

## Scores

| Metric | Score |
|---|---|
| Environment Isolation | **2/10** |
| Deployment Readiness | **5/10** |
| Rollback Readiness | **3/10** |
| Disaster Recovery | **3/10** |
| Monitoring & Alerting | **5/10** |
| Secrets Management | **6/10** |
| Operational Readiness | **5/10** |
| Infrastructure Security | **7/10** |
| **Overall Production Operations** | **4.5/10** |
| Estimated Production Infrastructure Readiness | **~48%** |

Two scores moved **down** from Phase 10, because this phase looked harder at
specific things rather than because anything regressed:

- **Environment Isolation 3 → 2.** Phase 10 assessed separation. This phase
  required a migration plan, which surfaced that isolation is not one task but
  four sequenced phases across every service — and that Firebase project count
  is not even knowable without platform access.
- **Monitoring & Alerting 7 → 5.** Phase 10 scored *telemetry coverage*, which is
  genuinely good. This phase scored **monitoring and alerting together**, and
  alerting does not exist: no rules configured, no uptime monitor, no paging
  mechanism. Telemetry that nothing watches is instrumentation, not monitoring.

**Operational Readiness holds at 5** despite substantial new documentation
because documentation is not capability. Runbooks, checklists, and an incident
framework now exist; none has been executed.

## P0 Issues

**1. No environment separation.** One Supabase project, one backend on a
`*.replit.dev` dev domain. Testing SOS writes to the table that would hold real
emergencies. Migration plan: `01-Environments.md`. *Infrastructure. Requires
platform access.*

**2. No functioning rollback for a mobile release.** OTA is inert
(`easProjectId` placeholder) **and** no prior build exists to re-promote. Two of
four branches in the rollback decision tree terminate at "roll forward, no fast
path." For a safety app, a bad release means hours-to-days of exposure.
*Platform configuration — `eas init`. The single highest value-per-effort item
across both phases.*

## P1 Issues

1. **No alerting exists.** No Sentry rules verifiable, no uptime monitor, no
   paging. Every P1 threshold in `06-Monitoring.md` is a recommendation, not a
   control. "Page on-call" is currently aspirational. *Platform.*
2. **Backups and PITR unverified; restore never rehearsed.** RPO unknown.
   Drill procedure: `05-Disaster-Recovery.md`. *Platform.*
3. **`/ready` always returns HTTP 200**, even with `firebase` and `supabase`
   both false — so any status-code-only probe routes traffic to a
   mis-provisioned instance whose rate limiting and SOS idempotency are failing
   open. Deliberately **not** fixed in code (an autoscaler may depend on the
   current behaviour); addressed operationally by
   `scripts/verify-deployment.sh`. *Code change deferred; tooling delivered.*
4. **No migration rollback path.** All 9 migrations are forward-only; the only
   recovery for a bad migration is an unverified PITR restore. *Infrastructure.*
5. **`journey_escalations` and `app_users` lack RLS** (carried from Phase 10).
   `journey_escalations` records which users had a safety escalation.
   *Infrastructure. Requires DBA.*
6. **Rate limiting and SOS idempotency fail open silently** (carried).
   A deploy missing the service-role key removes all abuse protection *and* SOS
   dedup — uncapped spend plus duplicate emergency SMS. *Operational: make
   `rate_limit_fail_open` page.*
7. **No release tagging.** Zero git tags. Incident response currently begins with
   archaeology to determine what shipped. *Process.*
8. **Scheduled work may never run.** pg_cron scheduling silently skips if the
   extension is absent; the `journey-deadline-check` Edge Function is scheduled
   by nothing in the repo. *Platform.*

## P2 Issues

1. No audit logging — no table, no code. After a suspected compromise there is
   no way to establish what was accessed. *Schema + backend; post-freeze.*
2. No index supports `get_overdue_journeys()`, intended to run every 60 seconds.
3. Credentials in `.replit` (publishable class — P2, not a breach).
4. No secret rotation policy or expiry tracking.
5. No user-communication channel for incidents.
6. Unbounded queries (`listForUser`, `/mine`, `db.profiles.select()`).
7. No Sentry environment tagging — staging noise will pollute production
   alerting once staging exists.
8. Two dependency advisories in runtime chains, neither independently
   upgradable.

## P3 Issues

`schema_migrations` lacks RLS; no user-facing CHANGELOG; build-number collision
risk with `appVersionSource: local`; no webhook replay protection (accepted as
proportionate); `owner` undefined when `EXPO_PUBLIC_EAS_OWNER` unset.

## Accepted Changes

### `scripts/verify-deployment.sh` — deployment verification tooling

- **Release Freeze Classification:** Accepted — operational tooling. Not a
  Launch Blocker.
- **Reason:** `/ready` returns 200 unconditionally, so no probe can distinguish
  a healthy instance from one with Supabase entirely unconfigured — a state in
  which rate limiting and SOS idempotency both fail open. No deployment
  verification of any kind existed.
- **Risk:** None. A standalone POSIX shell script performing two HTTP GETs
  against public endpoints. Nothing imports it; it is in no build path; it
  writes nothing but two temp files it then deletes.
- **Regression Risk:** None — structurally incapable of affecting the
  application or backend.
- **Rollback:** Delete the file.
- **Expected Benefit:** A mis-provisioned deploy is caught before traffic
  reaches it, with an explicit warning about the fail-open consequence.
  Required as the acceptance gate for Phase B of the environment migration.
- **Verification:** tested against a local mock across five cases —
  all-present (pass), missing-optional (fail), missing-optional with
  `--allow-degraded` (pass), missing-required (fail even with the flag), and
  unknown-integration (surfaced). Two real bugs were found and fixed during
  testing: a `curl` fallback producing `000000` instead of `000`, and shell
  variables not exported into `process.env`.

### `docs/operations/` — 12 documents

- **Classification:** Accepted — documentation. No code impact.

## Rejected Changes

| Proposal | Why |
|---|---|
| Change `/ready` to return 503 when required integrations are missing | Two-line change, genuinely tempting. Rejected because an autoscaler or platform health check may already depend on 200; flipping it blind could remove instances from rotation and cause the outage it prevents. Whether anything consumes `/ready` requires platform access. |
| Create environments | Requires platform access. |
| Add `eas.json` `env` blocks | Blocked on a staging backend; doing it now points two profiles at the same services and calls it separation. |
| Apply RLS migration for `app_users` / `journey_escalations` | Untestable without a database; blind DDL against the only production DB is worse than the documented finding. SQL is provided for a DBA. |
| Add the `get_overdue_journeys()` index | Same reasoning — migration, untestable here. |
| Add audit logging | Schema + backend change; not required for operational *correctness*, only forensics. |
| Create a release workflow | Needs `EXPO_TOKEN` and store credentials that do not exist. |
| Back-date git tags | They would be fiction. |
| Add `.limit()` / move the chat limiter / enforce chat auth | Application behaviour changes. |
| Remove `.replit` credentials | Breaks the dev environment unless Secrets are populated first. |

## Infrastructure Tasks Remaining

1. Staging Supabase + backend + `eas.json` env blocks (`01-Environments.md`
   Phases A–C) — **P0**
2. Apply RLS to `app_users` and `journey_escalations`; re-run
   `verify_backend_hardening.sql` — **P1**
3. Add the `get_overdue_journeys()` supporting index
4. Move the backend off the `*.replit.dev` dev domain
5. Establish a down-migration convention, or accept PITR as the only path and
   verify it works

## Platform Tasks Remaining

1. `eas init` — restores rollback capability — **P0**
2. Configure Sentry alert rules; `rate_limit_fail_open` and
   `sos_alert_dispatch_failed` must **page** — **P1**
3. Confirm Supabase backup tier; enable PITR — **P1**
4. Enable pg_cron; verify the cleanup job exists — **P1**
5. Schedule the `journey-deadline-check` Edge Function — **P1**
6. Uptime monitor on `/healthz`
7. Paging/on-call tooling
8. Branch protection on `main` + a GitHub `production` environment gate
9. Fill `ascAppId` / `appleTeamId`; register store credentials
10. Sentry environment tagging
11. Move `.replit` values into Replit Secrets, then remove the block
12. Copy all secrets into a team vault
13. Certificate expiry calendar with 30-day reminders
14. Cost alerts on Twilio / OpenAI / Resend / Places
15. Establish a user-communication channel

## Manual Validation Remaining

1. **Restore drill** (`05-Disaster-Recovery.md`) — produces real RTO/RPO
2. **Production dry run** (`11-Dry-Run.md`) — blocked on staging + `eas init`
3. First execution of the Maestro `safe` suite
4. Device matrix on the minimum pool
5. Real sandbox purchase and restore
6. Apple/Google Sign In on physical devices
7. 4-hour backgrounded journey soak test
8. End-to-end alert test: break something, confirm a phone rings

## Certification decisions

### Internal Production Dry Run — **Not yet**

The dry run has two hard prerequisites it cannot proceed without: a staging
environment (or it rehearses against production, defeating the purpose) and
`eas init` (or the OTA rollback rehearsal has no mechanism to exercise). The
design is complete and ready to execute the moment both exist.

**Certified for:** a *partial* dry run covering Stages 1–3 (deploy, verify,
monitor) against the current single environment, provided no destructive step is
attempted and the SOS scenario uses tester-owned numbers only.

### Staging Production Rehearsal — **No**

Blocked on the same P0: there is no staging environment to rehearse in. This is
not a judgement about quality; the prerequisite simply does not exist.

### Public Production Launch — **No**

Three things separate "the app works" from "we can operate it safely," and none
is an application defect:

1. **No environment isolation.** Every test touches production data.
2. **No functioning rollback.** A bad release means hours-to-days of exposure in
   an app people rely on during emergencies.
3. **No alerting.** 50 telemetry events are emitted and nothing watches them. A
   failure would be reported by users, not detected by operators.

The application itself has passed eleven certifications and this phase found no
new P0 defect in it. The gap is entirely operational.

**Conditions for public launch** — all platform/infrastructure, no code changes:

1. Staging exists; emergency-path testing points at it
2. `eas init` done; OTA publish **and rollback** demonstrated end-to-end
3. Supabase backups confirmed; one restore rehearsed successfully
4. Alerting live, with `rate_limit_fail_open` and `sos_alert_dispatch_failed`
   paging a human — verified by actually breaking something
5. RLS applied to `journey_escalations` and `app_users`
6. pg_cron and the Edge Function schedule both confirmed running
7. Uptime monitoring on `/healthz`
8. Full production dry run (`11-Dry-Run.md`) passed
9. Release tagging adopted

Meet these nine and I would certify public launch without reservation. The
application side is already there; this is a matter of days of platform work,
not months of engineering.

## Verification performed for this pass

`npx tsc -p tsconfig.json --noEmit`: 0 errors. `pnpm --filter
@workspace/suraksha run lint`: 0 errors (9 pre-existing warnings, unchanged).
`pnpm run test`: 100/100 passing. `npx madge --circular`: clean across 217
files. `npx expo export --platform web`: builds clean.
`scripts/verify-deployment.sh`: exercised across five scenarios against a local
mock, all behaving correctly.

**No application code was modified this phase.** The only non-documentation
addition is a standalone operator script that nothing imports.
