# 12. Production Operations Certification

## Scope and method

Audited environments, secrets, CI/CD, EAS build config, versioning, monitoring,
runbooks, disaster recovery, release operations, infrastructure security, and
scalability — against actual repository evidence. No Supabase, Firebase, Expo,
Apple, Google, RevenueCat, or Sentry console access existed, so every item that
depends on one is marked **requires platform access** rather than assumed.

## Scores

| Metric | Score |
|---|---|
| Environment Readiness | **3/10** |
| Secrets Management | **6/10** |
| CI/CD | **7/10** |
| EAS Build Readiness | **4/10** |
| Monitoring | **7/10** |
| Infrastructure Security | **7/10** |
| Disaster Recovery | **3/10** |
| Operational Readiness | **5/10** |
| Scalability | **6/10** |
| **Overall DevOps Readiness** | **5/10** |
| Estimated Production Operations Readiness | **~55%** |

**Why Environment is 3.** There is one environment, not three. Testing SOS today
means exercising the same database that would serve real users. Two prior
certifications instructed testers to "use a staging backend" — that instruction
is currently unsatisfiable.

**Why DR is 3.** Schema is fully reproducible from 9 ordered migrations; data
recovery rests on Supabase backups whose existence cannot be confirmed here and
a restore that has never been rehearsed. Combined with a non-functional OTA
channel, a bad release has no fast recovery path.

**Why EAS is 4.** Profiles are cleanly structured, but `easProjectId`,
`ascAppId`, and `appleTeamId` are all placeholders — so OTA is inert and iOS
submission cannot run.

**Why CI/CD and Monitoring are 7.** Both are now genuinely good. CI enforces
five gates after this phase; telemetry covers 50 events across every critical
subsystem with a verified PII-free design.

Overall 5/10 reflects a real asymmetry: **the application is in materially
better shape than the infrastructure around it.** The code has been through ten
certifications. The operational substrate has had one, today.

## P0 Issues

**1. No environment separation.** One Supabase project, one backend (on a Replit
*dev* domain), no staging. Emergency-path testing hits production data.
*Infrastructure change. Requires platform access.*

## P1 Issues

1. **OTA is configured but inert** — `easProjectId` placeholder, so the fastest
   rollback path does not exist. For a first release with no prior build to
   re-promote, there is effectively no fast rollback at all. *Platform config —
   `eas init`. Highest value-per-effort item in this phase.*
2. **`journey_escalations` and `app_users` have no RLS.** `journey_escalations`
   records which users had a safety escalation. Remediation SQL is written in
   `10-Infrastructure-Security.md` but was deliberately **not applied** — it
   cannot be tested here, and blind DDL against the only production database is
   worse than the finding. *Infrastructure. Requires DBA.*
3. **Rate limiting and SOS idempotency fail open silently.** During a Supabase
   outage *or a deploy missing the service-role key*, the system loses all rate
   limiting and SOS dedup at once: uncapped Twilio/Resend/OpenAI spend and
   **duplicate emergency SMS to real contacts**. Behavior is by design; the gap
   is that `rate_limit_fail_open` is not a paging alert. *Operational.*
4. **Backups and PITR unverified.** RPO is unknown. *Platform access.*
5. **`/sakhi/chat` is an unauthenticated paid OpenAI call** with a per-process
   limiter (30 × N instances under autoscale). Cost-abuse vector. *Code change,
   deferred past freeze.*
6. **Scheduled work may silently never run.** pg_cron scheduling is wrapped in
   an exception handler that skips if the extension is absent; the
   `journey-deadline-check` Edge Function is scheduled by nothing in the repo.
   Both fail silently. *Platform config.*

## P2 Issues

1. Credentials in `.replit` — RevenueCat publishable keys and Supabase URL.
   Publishable by design, so not a breach, but a rotation obstacle and a
   public-repo risk. *Platform config.*
2. No secret rotation policy. *Operational.*
3. Two dependency advisories in runtime chains (`fast-xml-parser` via
   `firebase-admin`, `linkify-it` via the markdown renderer), neither
   independently upgradable. *Post-freeze.*
4. No uptime monitoring on `/healthz`. *Platform.*
5. No alerting configuration verifiable from the repo. *Platform.*
6. Unbounded queries (no `.limit()` on `listForUser`, `/mine`,
   `db.profiles.select()`). *Code, post-freeze.*
7. No `env` block per EAS profile — premature until staging exists. *Deferred.*

## P3 Issues

1. `schema_migrations` lacks RLS (operational metadata).
2. Dead `extra.backendUrl` config in `app.config.ts` — misleading enough that it
   caused a documentation error, now corrected.
3. No git tags or user-facing CHANGELOG.
4. Build-number collision risk with `appVersionSource: local` across machines.
5. No webhook replay protection (proportionate — accepted).
6. `owner` undefined when `EXPO_PUBLIC_EAS_OWNER` unset.

## Accepted Changes

### 1. CI pipeline extended — build infrastructure

- **Classification:** Accepted — build infrastructure (permitted by this
  phase's Section 3). Not a Launch Blocker.
- **Reason:** Four checks the project depends on were unenforced by CI. A lint
  error — including an `import/no-restricted-paths` architecture-boundary
  violation, the exact class of defect that rule exists to catch and that
  actually occurred during the UX phase — could merge green.
- **Risk:** None to application behavior. No application file, dependency, or
  lockfile entry touched. madge runs via pinned `npx --yes madge@8.0.0`
  specifically to avoid a lockfile change during freeze.
- **Regression risk:** None to the app. CI-side risk is a transient fetch
  failure, which fails the run rather than passing it incorrectly.
- **Rollback:** `git revert` the workflow change.
- **Expected benefit:** Lint, circular-dependency, and build regressions are
  caught before merge instead of depending on a human remembering.
- **Files:** `.github/workflows/ci.yml`.

### 2. Documentation correction — `05-TestFlight-Guide.md`

- **Classification:** Accepted — documentation correction.
- **Reason:** The previous phase's guide stated that a build with an unset
  backend URL "will fire requests at `https://example.com`." That is wrong.
  `app.config.ts:6` does default to that value, but it only reaches
  `extra.backendUrl`, which **nothing reads** (verified). The network layer uses
  `getBackendUrl()`, which returns `""` and causes `apiClient` to skip the
  request. Behavior is safe, not broken — and an operator acting on the old text
  would have chased a non-existent bug.
- **Risk / regression risk:** None — documentation only.
- **Rollback:** Revert the edit.
- **Files:** `docs/testflight/05-TestFlight-Guide.md`.

### 3. `docs/devops/` — 12 documents

- **Classification:** Accepted — documentation. No code impact.

## Rejected Changes

| Proposal | Why rejected |
|---|---|
| Apply the RLS migration for `app_users` / `journey_escalations` | Cannot be tested — no database here. Blind DDL against the only production DB is a worse risk than the documented finding. SQL is provided for a DBA. |
| Fill `eas.json` / `app.config.ts` placeholders | Requires real IDs from Apple, Google, Expo. Inventing them is worse than leaving them visibly unfilled. |
| Remove credentials from `.replit` | Would break the dev environment — those values are how Replit injects env vars. Correct order is Secrets first, then removal. Requires platform access. |
| Make `pnpm audit` blocking | Would fail every build for advisories nobody is permitted to fix under freeze (resolution requires an Expo SDK bump). Report-only, with the reasoning written into the workflow. |
| Add a `release.yml` with EAS build/submit | Needs `EXPO_TOKEN` and store credentials that do not exist. A workflow that cannot run is worse than an honest gap. |
| Enforce auth on `/sakhi/chat` | Behavior change. Out of freeze scope. |
| Add `.limit()` to unbounded queries | API behavior change. Out of freeze scope. |
| Enable Sentry performance tracing | Changes runtime behavior and sampling cost. |
| Add per-profile `env` blocks to `eas.json` | Would point two profiles at the same services and call it separation. |
| Remove dead `extra.backendUrl` | Cosmetic; documented instead. |
| Git-history rewrite for `.replit` values | Publishable identifiers. Real coordination cost, negligible security gain. |

## Infrastructure Tasks Remaining

1. Create a staging environment — Supabase project, backend deployment, and
   per-profile `eas.json` env blocks (**P0**).
2. Apply the RLS migration for `app_users` and `journey_escalations`, then
   re-run `migrations/tests/verify_backend_hardening.sql` (**P1**).
3. Add an index supporting `get_overdue_journeys()`'s predicate — it is intended
   to run every 60 seconds with no index today.
4. Move the backend off a `*.replit.dev` dev domain onto a stable production
   host.

## Platform Tasks Remaining

1. `eas init` — makes OTA and therefore fast rollback real (**P1, highest
   value-per-effort**).
2. Fill `ascAppId` / `appleTeamId`; register App Store Connect and Play
   credentials.
3. Confirm Supabase backup tier; enable PITR; **rehearse a restore**.
4. Enable pg_cron and verify the cleanup job actually exists.
5. Schedule the `journey-deadline-check` Edge Function at `* * * * *`.
6. Configure Sentry alert rules — `rate_limit_fail_open` and
   `sos_alert_dispatch_failed` must page.
7. Point an uptime monitor at `/healthz`.
8. Move `.replit` values into Replit Secrets, then remove the block.
9. Record certificate expiry dates with 30-day reminders.
10. Copy all secrets into a team vault — platform account loss is currently
    unrecoverable.
11. Verify Google Maps / Places API key restrictions.

## Would I certify this application for Production Operations?

**No — not yet.** This is a genuine "not yet," not a formality, and the reason is
narrow enough to be fixable in days rather than months.

The blocker is not the application. Ten certifications have left the code in
good shape, and this phase found no P0 defect *in it*. The blocker is that the
operational substrate cannot yet support running it safely:

1. **There is no staging environment.** Every test of the emergency path today
   runs against the same database real users would use.
2. **There is no working rollback.** OTA is inert and no prior build exists, so a
   bad release means hours-to-days of exposure — in an app people rely on in
   emergencies.
3. **Data recovery is unverified.** Backups may exist; a restore has never been
   attempted.

Those three are what separate "the app works" from "we can operate it." None
requires a code change. All three are platform and infrastructure work.

**What I would certify today:** continued **Internal TestFlight** distribution
(consistent with `docs/testflight/10-TestFlight-Certification.md`), with the
explicit understanding that testers are exercising production data and that a
bad build cannot be rolled back quickly.

**Conditions for production certification** — all platform/infrastructure, none
code:

1. Staging environment exists and emergency-path testing is pointed at it.
2. `eas init` complete; an OTA publish **and rollback** demonstrated end-to-end.
3. Supabase backups confirmed and one restore rehearsed successfully.
4. RLS applied to `journey_escalations` and `app_users`; verification harness
   re-run.
5. pg_cron and the Edge Function schedule both confirmed running.
6. Sentry alerting live, with `rate_limit_fail_open` and
   `sos_alert_dispatch_failed` paging a human.
7. Uptime monitoring on `/healthz`.

Met those seven and I would certify without reservation — the application side
is already there.

## Verification performed for this pass

`npx tsc -p tsconfig.json --noEmit`: 0 errors. `pnpm --filter
@workspace/suraksha run lint`: 0 errors (9 pre-existing warnings, unchanged).
`pnpm run test`: 100/100 passing. `npx madge --circular`: clean across 217
files. `npx expo export --platform web`: builds clean.

No application code was modified this phase. The only non-documentation change
is `.github/workflows/ci.yml`, which cannot affect application behavior.
