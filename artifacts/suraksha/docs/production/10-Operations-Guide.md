# 10. Operations Guide

Day-to-day operation. Deployment procedure, security review, and the tooling
added this session.

## Production deployment guide

### Backend

```sh
# 1. Verify the candidate locally
pnpm run typecheck && pnpm -r --if-present run test

# 2. Deploy via the Replit deployment UI (autoscale target, per .replit)

# 3. VERIFY — not optional
sh scripts/verify-deployment.sh https://<backend-url>
```

The verification step exists because `/ready` returns **HTTP 200
unconditionally**, even with Firebase and Supabase entirely unconfigured. A
status-code-only probe cannot tell a healthy instance from a mis-provisioned
one — and a mis-provisioned one is not merely degraded: without the service-role
key, rate limiting and SOS idempotency both fail open, so it has no abuse
protection and can send duplicate emergency SMS.

Exit codes: `0` pass · `1` failed check · `2` usage/unreachable.
`--allow-degraded` accepts missing optional integrations, so a degraded deploy
is always a deliberate decision.

### Mobile

```sh
cd artifacts/suraksha

node ../../scripts/check-env.mjs production --env-file .env.production
eas build --profile production --platform all
eas submit --profile production --platform ios
```

Run `release-validation.yml` (manual dispatch) against the release commit first
— it re-runs every gate and rejects unresolved `TODO_*` placeholders in
`eas.json`.

### Migrations

```sh
cd artifacts/api-server
# SUPABASE_DB_URL must point at the intended project — check twice
pnpm migrate
psql "$SUPABASE_DB_URL" -f migrations/tests/verify_backend_hardening.sql
```

**Never bundle a migration with a mobile release.** If both ship together and
something breaks, you cannot tell which caused it — and they have completely
different rollback paths (a redeploy versus an unverified PITR restore).

## Tooling reference

| Tool | Purpose | Added |
|---|---|---|
| `scripts/verify-deployment.sh` | Post-deploy health + integration gate | Phase 11 |
| `scripts/check-env.mjs` | Pre-build env validation, strict for production | **This phase** |
| `.github/workflows/ci.yml` | Per-PR gates + artifact + secret scan | Phases 10–11 |
| `.github/workflows/release-validation.yml` | Manual release-candidate validation | **This phase** |
| `migrations/tests/verify_backend_hardening.sql` | Post-restore RLS verification | Backend hardening |

## Routine operations

**Daily:** check Sentry for new issue types; confirm crash-free rate; scan for
`rate_limit_fail_open`; review cost dashboards.

**Weekly:** review the dependency-audit output; check DB growth (confirms the
pg_cron cleanup is running); confirm `cron.job` still contains the cleanup
entry; review `sos_alert_dispatch_failed` — should be flat zero.

**Monthly:** review access lists; check certificate expiry runway; review known
issues; confirm backups are still being produced.

**Quarterly:** restore drill (`07-Backups.md`); rotation review
(`04-Secrets.md`); update RTO/RPO from measured drill data.

---

## Infrastructure security review

### IAM and least privilege

**Verified in code:** the mobile app uses the anon/publishable key with a
Firebase ID token via the `accessToken` callback; RLS authorises on the `sub`
claim. No `SERVICE_ROLE` string exists anywhere under `artifacts/suraksha`.

**Verified in migrations:** `increment_rate_limit` is `SECURITY DEFINER` granted
only to `service_role`; `get_live_session()` is `SECURITY DEFINER` granted to
`anon, authenticated` (deliberate — public share links); `get_overdue_journeys()`
has `REVOKE ALL FROM PUBLIC`.

**Requires platform access:** cloud IAM roles; who can read Replit Secrets;
who can trigger production builds; whether MFA is enforced.

### Service accounts

| Account | Scope | Note |
|---|---|---|
| Firebase service account | Token verification, custom-token minting | Backend only |
| Supabase service role | Full RLS bypass | **Tightest access list of any credential** |
| Google Play service account | Play submission | Not in repo (correct) |
| App Store Connect API key | iOS submission | Not in repo (correct) |

### API keys

All `EXPO_PUBLIC_*` keys ship inside the binary and are extractable — they are
not secrets. Security rests on RLS and token verification, not key secrecy.
Maps/Places keys should be restricted by bundle ID / package+SHA-1 / IP rather
than rotated.

### Webhook security

RevenueCat webhook authenticates via shared secret compared with
`crypto.timingSafeEqual`, guarded by a length check, and **fails closed** (501
`not_configured`) when the secret is unset. No body HMAC and no replay
protection — proportionate for a webhook that flips one boolean. **No change
recommended.**

### Supabase

RLS enabled with owner-scoped policies on 8 tables; deny-all (service-role only)
on `sos_idempotency_cache`, `rate_limit_counters`, `email_otp_codes`.

**Open gap, carried:** `app_users` and `journey_escalations` have **no RLS
statement**. `journey_escalations` records which users had a safety escalation —
exactly the data RLS exists to protect. Remediation SQL is in
`docs/devops/10-Infrastructure-Security.md`. **Not applied** — it cannot be
tested without a database, and blind DDL against the only production database is
worse than the documented finding. Requires a DBA.

### Firebase

Firebase is used for **authentication only** — verified by a repo-wide grep for
`firestore` / `getFirestore` / `firebase/database` / `firebase/storage`
returning zero matches. Absence of `firestore.rules` is therefore correct, not
an oversight. All data lives in Supabase.

### Network exposure

Three security headers, a 100 kb JSON body limit, and CORS driven by
`CORS_ALLOWED_ORIGINS` that **defaults to rejecting all cross-origin browser
requests** when unset. Requests without an `Origin` (native app,
server-to-server) are unaffected. Correct default.

### Audit logging

**Absent** — no audit table, no audit code, verified by search. Structured
request logs and `captureError`/`captureAlert` exist, but there is no
tamper-evident record of privileged actions. After a suspected compromise there
would be no way to establish what was accessed from application data alone.

Not implemented: it is a schema + backend change, required for *forensics* not
*correctness*. P2 for the first post-freeze release.

## Release Freeze classification

This document is process and reference. The tooling it describes
(`check-env.mjs`, `release-validation.yml`) is classified in
`01-Environment-Setup.md` and `03-CI-CD.md`.
