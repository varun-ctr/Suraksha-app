# 7. Operational Runbooks

> Runbooks §7.1–§7.10 (production outage, backend, Supabase, Firebase, Maps,
> RevenueCat, notifications, Apple, emergency rollback, hotfix) are in
> `docs/devops/07-Runbooks.md` and are **not restated**. This document adds the
> four scenarios that phase did not cover.

## Standing principle for every runbook

**Establish first whether emergency features still work.** SOS activation,
countdown, and cancellation are entirely client-local — no network, no location
required. If the app launches, SOS works. Most "outages" in this system do not
touch the emergency path, and saying so accurately prevents both panic and
misleading user communication.

---

## §7.11 OpenAI outage / quota exhaustion

**Detect:** `/sakhi/chat` returning 503; OpenAI spend or error-rate alert;
user reports that Sakhi is unresponsive.

**Blast radius — small and well-contained.** Sakhi chat only. Verified from
code: the route responds 503 when no key is configured, and the mobile client
has a dedicated offline banner with a retry button rather than a generic error.
SOS, journey, contacts, maps, and auth are unaffected.

1. Check OpenAI status and the billing dashboard. **Quota/billing exhaustion is
   more likely than an outage.**
2. If spend is anomalous rather than merely exhausted, treat it as possible
   abuse: `/sakhi/chat` **does not enforce authentication** (the Firebase token
   is verified but failure does not block), and its rate limiter is a
   per-process in-memory map — so the effective limit is 30/hr × N instances.
   See `docs/devops/10-Infrastructure-Security.md`.
3. Short-term containment without a code change: unset the OpenAI key. The route
   then returns 503 cleanly and the app shows its offline fallback. **This is a
   deliberate feature-off switch, not a failure.**
4. Restore the key once quota is raised or abuse is blocked.
5. Follow-up: move the limiter to the shared Supabase store and enforce auth —
   both code changes, deferred past freeze.

---

## §7.12 Database corruption

**Detect:** unexpected constraint violations; wrong row counts; RLS behaving
inconsistently; application errors immediately after a migration.

**Severity: 1.** This is the scenario with the least-proven recovery path in the
system — no down-migrations exist, and PITR is unverified.

1. **Do not attempt an ad-hoc repair.** The instinct to "just fix the rows" is
   how recoverable incidents become unrecoverable. Snapshot first.
2. **Determine the blast radius.** Which tables? Emergency data
   (`sos_events`, `journeys`, `live_sessions`, `emergency_contacts`) is the
   priority — that is real people's safety history.
3. **Decide: stop writes or not.** Taking the backend offline stops automatic
   SOS SMS dispatch. Client SOS and journey timing continue regardless. For a
   safety app, degraded-but-up usually wins unless corruption is actively
   spreading.
4. **Restore** per `05-Disaster-Recovery.md` Scenario A. Prefer PITR to just
   before the corrupting event.
5. **Verify** with `migrations/tests/verify_backend_hardening.sql` — a restore
   that returns with wrong RLS is worse than one that fails loudly.
6. **Re-enable pg_cron** and confirm the cleanup job exists; `003` silently
   skips scheduling when the extension is absent.
7. **Reconcile:** clients re-send queued SOS records on reconnect, and
   idempotency keys prevent duplicates — some of the gap self-heals.
8. **Postmortem must answer:** why was there no down-migration, and was PITR
   actually available when needed?

---

## §7.13 Credential leak

**Detect:** secret scanner alert; anomalous third-party spend; unexplained data
access; a repository made public with credentials in history.

**Triage by credential class — the response differs sharply.**

### Class A — high privilege (Supabase service-role, Firebase service account)

**Severity 1. Full RLS bypass; treat as a data breach until disproven.**

1. **Rotate immediately.** Supabase: generate a new service-role key, update
   platform secrets, redeploy. Firebase: revoke and re-issue the service account.
2. Expect brief backend degradation during rotation. **Critically:** while the
   service-role key is absent or wrong, rate limiting and SOS idempotency
   **fail open** — watch Twilio/Resend spend and `rate_limit_fail_open` alerts
   throughout the rotation window.
3. **Assess exposure.** There is **no audit log** (`03-Secrets.md`), so
   determining what was accessed is currently not possible from application
   data. Fall back to Supabase platform logs — **requires platform access**, and
   retention is unverified.
4. Engage legal/privacy obligations. This app holds location history and
   emergency contacts; breach-notification duties likely apply.
5. Notify affected users if exposure is confirmed or cannot be excluded.

### Class B — third-party service keys (OpenAI, Twilio, Resend, Places)

**Severity 2. Cost and abuse exposure, not user-data exposure.**

1. Rotate the key at the provider.
2. Review spend for the exposure window.
3. Apply provider-side spend caps if not already set.

### Class C — publishable/client keys (RevenueCat `appl_`/`goog_`, Supabase anon)

**Severity 3–4. Usually not an incident.** These are compiled into every app
binary by design and extractable from any IPA or APK. The `.replit` finding
(`docs/devops/02-Secrets.md`) is this class.

1. Confirm it is genuinely a publishable key, not a secret one.
2. Rotate at the next convenient window; do not treat as an emergency.
3. **Do not rewrite git history for these** — real coordination cost, negligible
   security gain.

### Always

- [ ] Remove the credential from wherever it leaked
- [ ] Rotate even if exposure seems unlikely — rotation is cheap, certainty is not
- [ ] Record in the incident timeline which class it was and why
- [ ] Follow up: enable push protection / secret scanning at the repository level

---

## §7.14 High crash rate

**Detect:** crash-free sessions below threshold (`06-Monitoring.md`); Sentry
issue-volume spike; store reviews reporting crashes.

1. **Is it crash-on-launch?** This is the distinction that determines severity.
   - **Yes → Severity 1.** The app is unusable, which means **local SOS is
     unreachable**. For a safety app this is the most serious failure mode that
     exists. Go to §7.9 emergency rollback immediately; halt the phased rollout
     before investigating further.
   - **No → Severity 2.** Continue below.
2. **Scope it in Sentry:** which OS versions, device models, app version? A
   crash confined to one OS version is a different problem from one affecting
   everyone.
3. **Is it new?** Correlate against the release timeline. If it began with a
   specific build, that build is the suspect.
4. **Check `crash_before_render` specifically.** Its presence means the failure
   is at module-eval time — before React mounts, before `ErrorBoundary` can
   catch anything. Historically this class came from an unguarded native-module
   import; `core/capabilities/nativeCapabilities.ts` exists precisely to prevent
   a repeat. A new occurrence suggests a native import that bypassed that guard.
5. **Contain:** halt the rollout. OTA rollback would be correct for a JS-only
   crash but is **inert** (`04-Rollback.md`).
6. **Verify the fix** on the affected OS/device combination specifically, not
   just on a working device.
7. **Postmortem:** why did the regression gate not catch it? If the crash is
   reachable in a Maestro `safe` flow, that flow was never executed — which is
   itself the finding.

---

## Cross-cutting: what to tell users

For any incident, answer one question first and state it plainly:

> **Can users still trigger and cancel an SOS?**

Almost always yes — that path is local. Saying "the app is down" when emergency
features work is actively harmful in a safety app: a user who believes SOS is
unavailable may not attempt it when they need it.

No user-communication channel currently exists (`docs/devops/08-Disaster-Recovery.md`).
Establishing one is an operational task, not a code change.
