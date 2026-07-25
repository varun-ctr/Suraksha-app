# 8. Disaster Recovery

Every item is classified **Verified** (from repository evidence), **Requires
platform access**, or **Unknown**. Nothing is asserted that could not be checked.

## Backups and point-in-time recovery

| Item | Status |
|---|---|
| Supabase automated backups | **Requires platform access.** Supabase provides them by plan tier; nothing in the repo indicates the tier. |
| PITR enabled + retention window | **Requires platform access.** PITR is a paid add-on on most tiers — presence must not be assumed. |
| Backup restore ever tested | **Unknown.** No evidence of a restore drill anywhere in the repo. |
| Firebase Auth user export | **Requires platform access.** `firebase auth:export` exists; no scheduled export is configured here. |
| Migration replay | **Verified.** 9 ordered SQL migrations plus a `schema_migrations` tracking table (`scripts/migrate.ts`). Schema is reproducible from source. |

**The gap that matters:** schema is reproducible; **data is not**. Migrations
rebuild an empty database. Recovering actual user data — contacts, SOS history,
journeys — depends entirely on Supabase-side backups whose existence this
repository cannot confirm.

## Database restore procedure

**Requires platform access to validate.** Untested here.

1. Provision or select target Supabase project.
2. Restore from backup / PITR to the chosen timestamp.
3. Verify `schema_migrations` matches the expected head; run `pnpm migrate` for
   any gap.
4. Run `migrations/tests/verify_backend_hardening.sql` — this exists in the repo
   and asserts RLS behavior including that `anon` can neither read nor write
   `community_reports`. **This is a genuine asset**: a restore can be verified
   for correct security posture, not just for "it came back."
5. Re-point `SUPABASE_URL` if the project changed; redeploy backend.
6. Confirm pg_cron jobs exist (see below).

**Post-restore trap:** `003_cleanup_jobs.sql` schedules its pg_cron job inside
an exception handler that silently skips if pg_cron is unavailable. A restored
project without pg_cron enabled will run migrations "successfully" with **no
cleanup job**. `rate_limit_counters` and `sos_idempotency_cache` then grow
unbounded. Verify explicitly after any restore.

## Secrets recovery

| Item | Status |
|---|---|
| Where secrets live | **Verified** — platform env (Replit Secrets), not the repo |
| Secret inventory documented | **Verified** — `api-server/.env.example` lists every variable and what breaks without it. This is a genuinely good recovery artifact. |
| Secrets backed up outside the platform | **Unknown.** No evidence of a password manager or vault. |
| Recovery if the Replit account is lost | **Unknown / likely unrecoverable.** Each secret would need re-issuing from its provider. |

**Recommendation (operational process):** store a copy of every secret in a team
password manager. `.env.example` tells you *what* you need; nothing tells you
*what the values were*.

## Certificate and key expiry

**Requires platform access — none of this is in the repo, correctly.**

| Credential | Typical lifetime | Consequence of expiry |
|---|---|---|
| iOS Distribution certificate | ~1 year | Cannot build or submit |
| Provisioning profile | ~1 year | Cannot build |
| APNs auth key (`.p8`) | Does not expire | — |
| App Store Connect API key | Until revoked | Automated submission fails |
| Google Play service account | Until revoked | Play submission fails |

Certificate expiry is a **scheduled, predictable outage** that reliably surprises
teams because nothing warns until a build fails. Record expiry dates in a
calendar with a 30-day reminder. EAS can regenerate credentials, but not during
an incident under time pressure.

## Key rotation

Covered in `02-Secrets.md`. No rotation policy exists today — an operational
process gap, not a code gap.

## Incident response

| Item | Status |
|---|---|
| Runbooks | **Verified** — `07-Runbooks.md`, 10 scenarios |
| On-call rotation | **Unknown** — none in repo |
| Escalation path | **Unknown** |
| Alerting | **Requires platform access** — Sentry rules live in the dashboard; see `06-Monitoring.md` |
| Status page | **Not present** |
| User communication plan | **Not present** |

**For a safety app specifically:** the missing piece with real consequences is a
user-communication mechanism. If SOS dispatch is degraded, users need to know
that manual contact buttons still work. There is currently no channel to tell
them.

## RTO / RPO

**No RTO or RPO is defined anywhere in this repository.** Stating measured
numbers would be fabrication. What follows is a *proposal*, explicitly not a
measurement.

| Scenario | Proposed RTO | Proposed RPO | Achievable today? |
|---|---|---|---|
| Backend process down | 15 min | 0 (stateless) | ✅ Likely — Replit redeploy |
| Backend deploy broken | 30 min | 0 | ✅ Redeploy prior commit |
| Supabase outage | Provider-dependent | Provider-dependent | ❌ No control |
| Data corruption / bad migration | 4 h | 1 h (needs PITR) | ⚠️ **Unverified** — depends on PITR that may not be enabled |
| Bad mobile release (JS-only) | 1 h | 0 | ❌ **No** — OTA inert; realistically hours–days |
| Bad mobile release (native) | 24–72 h | 0 | ⚠️ Apple review-dependent |
| Total Supabase project loss | 8 h | Last backup | ❌ **Unverified** — untested restore |

**The two entries that should worry an operator:**

1. **Bad mobile release has no fast recovery.** OTA is inert, and for a first
   release there is no prior build to re-promote. Proposed 1h RTO is currently
   unachievable — it is hours to days. Fixing this is `eas init`: pure platform
   configuration, highest value-per-effort item in this document.
2. **Data-loss RPO is unverified.** It rests on PITR that may not be enabled and
   a restore that has never been rehearsed.

## Priority actions

| # | Action | Type | Why |
|---|---|---|---|
| 1 | Run `eas init`; verify OTA publish/rollback end-to-end | Platform config | Only fast rollback path; currently absent |
| 2 | Confirm Supabase backup tier and enable PITR | Platform config | RPO is currently unknown |
| 3 | Rehearse a restore into a scratch project; run the verify harness | Operational process | An untested backup is a hypothesis |
| 4 | Record certificate expiry dates with reminders | Operational process | Prevents a predictable outage |
| 5 | Copy secrets into a team vault | Operational process | Platform account loss is currently unrecoverable |
| 6 | Verify pg_cron is enabled and the cleanup job exists | Platform config | Silently skipped by design if absent |
| 7 | Define and publish RTO/RPO targets | Operational process | Cannot meet undefined targets |
