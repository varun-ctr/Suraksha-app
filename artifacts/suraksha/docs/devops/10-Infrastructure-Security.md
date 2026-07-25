# 10. Infrastructure Security

All findings below were verified by reading the actual migrations, routes, and
library code. Nothing here is inferred from convention.

## Row Level Security — strong, with three verified gaps

**Tables with RLS enabled and owner-scoped policies:** `profiles`, `sos_events`,
`journeys`, `subscriptions`, `notification_tokens`, `live_sessions`,
`emergency_contacts`, `community_reports` (read = any authenticated user;
write/update/delete = owner via `auth.jwt()->>'sub'`).

**Tables with RLS enabled and deliberately *no* policies** — deny-all to
`anon`/`authenticated`, reachable only by service-role: `sos_idempotency_cache`,
`rate_limit_counters`, `email_otp_codes`. This is correct and intentional.

`004_community_reports_rls_hardening.sql` closed a real prior hole: it dropped
`anon_server_insert` / `anon_server_select` and revoked `INSERT, SELECT` from
`anon`. `migrations/tests/verify_backend_hardening.sql` asserts anon can neither
read nor write. Good practice — the fix ships with its own proof.

### Gap: three tables have no RLS statement at all

| Table | Created | Contents | Assessment |
|---|---|---|---|
| `app_users` | `006_referential_integrity.sql` | Firebase uids only | **P1.** A complete list of user IDs is a user-enumeration surface. |
| `journey_escalations` | `009_retention_and_background_jobs.sql` | Which journeys escalated | **P1 — the more sensitive of the two.** This is a record of which users had a safety escalation. For this app that is exactly the kind of data RLS exists to protect. |
| `schema_migrations` | `scripts/migrate.ts` | Migration names | P3. Operational metadata. |

Verified by grep: RLS-enable statements appear only at `001:33`, `001:48`,
`002:26`, `004:87` across the whole migration set.

Whether these are actually reachable depends on the grants present in the
`public` schema — which requires database access to confirm. **This is why it is
P1 rather than P0: the exposure is plausible and should be treated as real until
disproven, but it has not been proven.**

**Remediation — NOT applied this phase, deliberately.** The fix is a short
migration:

```sql
ALTER TABLE public.app_users            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.journey_escalations  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.schema_migrations    ENABLE ROW LEVEL SECURITY;
-- No policies: service-role only, matching the established pattern for
-- rate_limit_counters / sos_idempotency_cache.
```

It was not written and committed because it cannot be tested here — there is no
database in this environment — and applying untested DDL to the only production
database, blind, is a worse risk than the finding. It requires a DBA with
Supabase access to apply and then re-run `verify_backend_hardening.sql`.
Classification: **infrastructure change, requires platform access.**

## API authentication — one genuinely questionable route

Every route was enumerated. Authentication is per-route; there is no global
middleware.

**Correctly unauthenticated:** `/healthz`, `/health`, `/api`, `/ready`,
`/sos/config` (read-only boolean), `/auth/email-otp/request` and `/verify`
(inherently pre-auth, and mitigated by dual rate limits, hashed codes, a
5-attempt lockout, and atomic single-use consumption).

**Correctly authenticated:** `/nearby-places`, `/auth/sessions`,
`/auth/account`, `/sos/alert`, `/community-reports` (+ `/mine`).

**The exception — `POST /sakhi/chat`.** The Firebase token is verified but
verification failure **does not block the request** (`sakhi.ts:188-196`); it is
advisory only. The route then makes a paid `gpt-4o-mini` call with
`max_completion_tokens: 8192`. Throttling is a **per-process in-memory `Map`**
(30/hr keyed by uid-or-IP), so with autoscale the effective limit is 30 × N
instances, and the IP fallback depends on `trust proxy` being correct.

**Assessment: P1 cost-abuse vector.** Not a data-security issue — no user data
is exposed — but an unauthenticated, horizontally-unbounded paid API call is the
kind of thing that produces a surprise invoice rather than an outage. Fixing it
means either enforcing auth (a behavior change, out of scope under freeze) or
moving the limiter to the shared Supabase store like every other route already
uses. Both are code changes; neither is freeze-appropriate without a stronger
trigger than "could be abused."

**No unauthenticated data-write route exists.** That is the important negative
finding.

## Rate limiting — fails open, by design, with real consequences

`rateLimit.ts` uses a Supabase table (`rate_limit_counters`) via an atomic
`increment_rate_limit` RPC — deliberately shared-store so counters survive
autoscale. Good design.

**It fails open in two places:**
- Missing `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` → `{ allowed: true }`,
  **silently** (`rateLimit.ts:32-33`).
- Any RPC error → `{ allowed: true }` after emitting
  `captureAlert("rate_limit_fail_open")` (`rateLimit.ts:50-55`).

SOS idempotency fails open the same way (`sos-alert.ts:105-128`).

This is documented as intentional, and for the emergency path the reasoning is
defensible: never block an SOS because a counter table is unavailable. But the
combined consequence should be stated plainly — **during a Supabase outage or a
misconfigured deploy, the system simultaneously loses all rate limiting and SOS
deduplication**, meaning uncapped Twilio/Resend spend and *duplicate emergency
SMS to real contacts*.

The misconfiguration case is the more dangerous of the two: an outage is loud,
whereas a deploy missing `SUPABASE_SERVICE_ROLE_KEY` is silent and could run
indefinitely with no protection. `rate_limit_fail_open` must be a **paging
alert**, not a dashboard metric (`06-Monitoring.md`).

## Webhook security — sound

RevenueCat webhook authenticates via shared secret compared with
`crypto.timingSafeEqual`, guarded by a length check. Fails **closed** (501
`not_configured`) when the secret is unset. On success it writes
`profiles.is_premium` via service-role.

Two limitations, both minor and correctly scoped: it is a bearer-secret rather
than a body HMAC, and there is no timestamp/replay protection. For a webhook
that only flips a boolean, and given the timing-safe comparison and fail-closed
default, this is proportionate. **No change recommended.**

## Least privilege / IAM

| Surface | Assessment |
|---|---|
| Mobile → Supabase | ✅ **Verified correct.** Uses the anon/publishable key with a Firebase ID token passed via the `accessToken` callback so RLS authorises on the `sub` claim. No `SERVICE_ROLE` string exists anywhere under `artifacts/suraksha`. |
| Backend → Supabase | Service-role, appropriate for a trusted server |
| `increment_rate_limit` RPC | `SECURITY DEFINER`, granted only to `service_role` |
| `get_live_session()` | `SECURITY DEFINER`, granted to `anon, authenticated` — deliberate, so public share links work without exposing the table |
| `get_overdue_journeys()` | `REVOKE ALL FROM PUBLIC` |
| Cloud IAM roles | **Requires platform access** — not verifiable from the repo |

One adjacent observation: the backend `community-reports` route falls back to
the anon key when the service-role key is absent. After migration 004 revoked
anon grants, that fallback path now fails rather than silently under-privileging
— an accidental but correct outcome.

## Firebase security rules — correctly absent

No `firestore.rules`, `database.rules.json`, `storage.rules`, or `firebase.json`
exists anywhere in the repo. Verified this is *expected*: a repo-wide grep for
`firestore`, `getFirestore`, `firebase/database`, `firebase/storage` returns
**zero matches**. Firebase is used for authentication only; all data lives in
Supabase. Absence of rules files is correct, not an oversight.

## Secret exposure

Covered in `02-Secrets.md`. Summary: no high-privilege secret is committed;
RevenueCat publishable keys and a Supabase project URL are committed in
`.replit` (P2 — publishable by design, but poor hygiene and a rotation
obstacle). No hardcoded secrets found in `api-server/src` or the mobile app; the
only literal that matches secret-shaped patterns is the deliberate
`"YOUR_GOOGLE_MAPS_API_KEY"` placeholder.

## Dependency vulnerabilities

Covered in `03-CI-CD.md`. 40 advisories (1 critical, 21 high), almost entirely
build tooling. The two in runtime chains — `fast-xml-parser` via
`firebase-admin`, `linkify-it` via the markdown renderer — are DoS-class and not
independently upgradable. Now surfaced by a report-only CI job.

## Transport and headers

`app.ts` sets three security headers, a 100 kb JSON body limit, and CORS driven
by `CORS_ALLOWED_ORIGINS` which **defaults to rejecting all cross-origin browser
requests** when unset. Requests with no `Origin` (native app, server-to-server)
are unaffected. Correct default.

## Priority summary

| # | Finding | Severity | Type |
|---|---|---|---|
| 1 | `journey_escalations` and `app_users` lack RLS | P1 | Infrastructure (migration + platform access) |
| 2 | Rate limiting + SOS idempotency fail open silently on misconfiguration | P1 | Operational (alerting) — behavior is by design |
| 3 | `/sakhi/chat` unauthenticated paid call, per-process limiter | P1 | Code change (deferred — out of freeze scope) |
| 4 | Credentials in `.replit` | P2 | Platform configuration |
| 5 | Runtime-chain dependency advisories | P2 | Post-freeze dependency work |
| 6 | No webhook replay protection | P3 | Accepted as proportionate |
