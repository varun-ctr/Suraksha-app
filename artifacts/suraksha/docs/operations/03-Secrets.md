# 3. Secrets, Credentials & Infrastructure Security

> Full secret inventory and the `.replit` finding are in
> `docs/devops/02-Secrets.md`; IAM/RLS/webhook analysis is in
> `docs/devops/10-Infrastructure-Security.md`. **New here:** access control,
> expiry tracking, least-privilege review, and audit logging.

## Standing findings (summary only — see Phase 10 for detail)

- **No high-privilege secret is committed.** Verified: no service-role key, no
  Firebase service account, no webhook secret, no Twilio/Resend/OpenAI key.
- **`.replit` commits RevenueCat publishable keys and the Supabase URL.** P2 —
  these are client-distributable by design and ship inside every app binary; the
  real costs are rotation friction and public-repo exposure, not a breach.
- **Store inventory:** platform env (Replit Secrets) is the only store in use.
  **EAS Secrets: not configured** (no `env` block in any profile).
  **GitHub Secrets: not used** — correct, since CI needs none.

## Access control — not verifiable from the repository

Every question below requires platform access and **must not be marked verified
without it**:

| Question | Where to check |
|---|---|
| Who can read Replit Secrets? | Replit workspace members |
| Who can trigger an EAS production build? | Expo organisation roles |
| Who can access the Supabase service-role key? | Supabase project members |
| Who can push to `main`? | GitHub branch protection + collaborators |
| Who holds the Apple Developer account role? | App Store Connect users |
| Is MFA enforced across all of the above? | Each provider |

**Recommended baseline:** MFA mandatory everywhere; service-role and Firebase
service-account access restricted to the smallest possible group; production
EAS builds restricted to a release role.

The most consequential of these is the Supabase **service-role key**. It bypasses
every RLS policy the backend-hardening phase established. Anyone holding it can
read every user's emergency contacts and location history. It deserves the
tightest access list of any credential in the system.

## Expiry tracking — does not exist

Nothing in this repository tracks credential expiry, and several credentials
expire on a schedule:

| Credential | Typical lifetime | On expiry |
|---|---|---|
| iOS Distribution certificate | ~1 year | Cannot build or submit |
| Provisioning profile | ~1 year | Cannot build |
| APNs auth key (`.p8`) | Does not expire | — |
| App Store Connect API key | Until revoked | Automated submission fails |
| Google Play service account | Until revoked | Play submission fails |
| Supabase / Firebase / OpenAI / Twilio / Resend keys | Non-expiring | — |

Certificate expiry is a **predictable, scheduled outage** that reliably
surprises teams, because nothing warns until a build fails — often under release
pressure. This is pure operational process: put the dates in a shared calendar
with a 30-day reminder. It costs minutes and prevents a class of self-inflicted
incident.

## Least privilege — audited where possible

| Surface | Assessment | Source |
|---|---|---|
| Mobile → Supabase | ✅ **Correct.** Anon/publishable key plus a Firebase ID token via the `accessToken` callback; RLS authorises on the `sub` claim. No `SERVICE_ROLE` string exists anywhere under `artifacts/suraksha`. | Verified |
| Backend → Supabase | Service-role, appropriate for a trusted server | Verified |
| `increment_rate_limit` RPC | `SECURITY DEFINER`, granted only to `service_role` | Verified |
| `get_live_session()` | `SECURITY DEFINER`, granted to `anon, authenticated` — deliberate, so public share links work without exposing the table | Verified |
| `get_overdue_journeys()` | `REVOKE ALL FROM PUBLIC` | Verified |
| Cloud IAM roles | — | **Requires platform access** |

## Audit logging — absent

**Verified by search: no audit table and no audit-logging code exists.** No
`audit_log` table in any of the 9 migrations; no audit-writing code in
`api-server/src`.

What exists instead:

- `pino-http` logs every backend request (method, URL, status), redacting
  `authorization` / `cookie` / `set-cookie` headers.
- `captureError` / `captureAlert` record errors and specific operational events.
- Supabase and Firebase keep their own platform-side logs (**requires platform
  access** to confirm retention).

What is missing is a **tamper-evident record of privileged actions** — who used
the service-role key, who deleted an account, who changed a secret. For a safety
app holding location history and emergency contacts, that is a real gap for
incident forensics: after a suspected compromise there would be no way to
establish what was accessed.

**Not implemented.** An audit-log table plus write paths is a database schema
change and backend code — squarely outside a freeze whose brief permits schema
changes only when "absolutely required for operational correctness." It is not
required for correctness; it is required for forensics. Recorded as a P2
recommendation for the first post-freeze release.

## Rotation strategy — still absent

No rotation policy exists. Recommended baseline is in
`docs/devops/02-Secrets.md`. The single most important entry: **rotate the
Supabase service-role key annually and immediately on any suspected exposure**,
because it is the one credential that defeats every RLS control in the system.

See `07-Runbooks.md` §7.11 for the credential-leak response procedure added this
phase.

## Release Freeze classification

No secrets change was made.

- **Rejected:** removing credentials from `.replit`. They are how Replit injects
  env vars; deleting them without first populating Replit Secrets breaks the dev
  environment. Correct order is documented in `docs/devops/02-Secrets.md`.
- **Rejected:** adding an audit-log table. Schema + backend change; not required
  for operational correctness.
- **Deferred to platform:** access-control review, MFA enforcement, expiry
  calendar, secret vault backup.
