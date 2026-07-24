# 2. Secrets Management

## Method

Scanned every git-tracked file for private-key blocks, JWT-shaped strings, and
known provider key prefixes (`AIza…`, `sk-…`, `sk_live_…`, `appl_…`, `goog_…`),
excluding lockfiles, binaries, and the source-dump archives. Read
`api-server/.env.example`, `api-server/src/lib/env.ts`, `core/config/env.ts`,
`.gitignore` (root and app), and `.replit`.

## Finding: credentials committed in `.replit` — P2, not P0

`.replit` is git-tracked and its `[userenv.shared]` block (lines ~38-50)
contains literal values:

```
EXPO_PUBLIC_SUPABASE_URL              https://bjeevqilbqxxtdhpvqlw.supabase.co
EXPO_PUBLIC_BACKEND_URL               https://<id>.pike.replit.dev/api-server
EXPO_PUBLIC_LIVE_TRACKER_URL          https://<id>.pike.replit.dev/live
SUPABASE_URL                          https://bjeevqilbqxxtdhpvqlw.supabase.co
EXPO_PUBLIC_REVENUECAT_TEST_API_KEY   test_…
EXPO_PUBLIC_REVENUECAT_IOS_API_KEY    appl_…
EXPO_PUBLIC_REVENUECAT_ANDROID_API_KEY goog_…
REVENUECAT_PROJECT_ID / …APP_ID ×3    proj…/app…
```

**Severity assessment — deliberately proportionate.** RevenueCat `appl_`/`goog_`
keys are *publishable client* keys: they are compiled into every app binary by
design and can be extracted from any IPA or APK by anyone who downloads the app.
Committing them adds little marginal exposure. A Supabase project URL is a public
endpoint, not a credential. These are identifiers, not secrets.

That is why this is **P2 and not P0**. Calling it a critical breach would be
inaccurate, and inaccuracy here costs credibility on the findings that do matter.

It is still a real problem for three concrete reasons:
1. **Rotation becomes a commit.** Rotating a RevenueCat key now requires a code
   change and a redeploy rather than a secret-store update.
2. **It pins one project into version control.** The single Supabase project and
   a specific Replit dev URL are baked into history — which is precisely the
   coupling that makes creating a staging environment (`01-Environment.md`)
   harder than it should be.
3. **Public-repo risk.** If this repository is ever made public, it hands over a
   complete map of project identifiers for free.

## Finding: no high-privilege secret is committed — verified

Explicitly **absent** from all tracked files:

- Supabase `service_role` key, and Supabase anon/publishable key
- Firebase service-account JSON or private key
- `REVENUECAT_WEBHOOK_SECRET`
- OpenAI, Twilio, Resend, Google Places keys
- Apple certificates, `.p8`/`.p12`/`.mobileprovision` files

All of these are read from platform environment at runtime
(`api-server/.env.example` documents each), and the app's own `dev` script pulls
`SUPABASE_PUBLISHABLE_KEY` from the environment rather than from `.replit`. This
is the correct arrangement and it is genuinely working.

## `.gitignore` posture — correct

Root `.gitignore` has `.env`, `.env.*`, with `!.env.example` re-included, under
an explicit comment. `artifacts/suraksha/.gitignore` additionally excludes
`ios/`, `android/`, `*.jks`, `*.p8`, `*.p12`, `*.key`, `*.mobileprovision`,
`*.pem`. The only tracked env file is `api-server/.env.example`, which contains
no values — only variable names and a genuinely useful description of what
breaks when each is missing.

## Secret store inventory

| Store | Used | Evidence |
|---|---|---|
| Replit Secrets / platform env | **Yes** — primary store for all high-privilege secrets | `.env.example` instructs it; `dev` script reads from env |
| EAS Secrets | **Not configured in-repo** | No `env` block in any `eas.json` profile. Whether EAS-side secrets exist requires Expo dashboard access. |
| GitHub Secrets | **Not used** | `.github/workflows/ci.yml` references no `secrets.*` — correct, since CI only typechecks/lints/tests and needs none |

## Missing secrets — documented per `02` requirements

Required before a production release, none present in-repo:

| Secret | Needed for | Where it must live |
|---|---|---|
| `EXPO_PUBLIC_EAS_PROJECT_ID` | EAS Update; currently `TODO_EAS_PROJECT_ID` | EAS / build env |
| `ascAppId`, `appleTeamId` | `eas submit`; currently `TODO_*` in `eas.json` | `eas.json` (non-secret) |
| Apple App Store Connect API key | Automated submission | EAS Secrets |
| `google-play-service-account.json` | Play submission (`eas.json` references the path) | EAS Secrets — **must not be committed** |
| `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` | Maps; currently falls back to `"YOUR_GOOGLE_MAPS_API_KEY"` | Build env |
| `EXPO_PUBLIC_SENTRY_DSN` | Mobile crash reporting — **without it all telemetry silently no-ops** | Build env |
| `SENTRY_DSN` | Backend error forwarding | Platform env |

The Sentry DSN deserves emphasis: every telemetry module in this app begins with
`if (!dsn) return;`. A production build without it is not partially observable —
it is entirely blind, silently. Nothing warns.

## Rotation strategy — does not exist

No rotation policy, schedule, or documentation exists in this repository, and no
key-versioning scheme is present. This is an **operational process gap**, not a
code gap.

Recommended baseline (process, requires platform access to enact):

| Credential | Trigger | Notes |
|---|---|---|
| Supabase service-role | Annually, or immediately on suspected exposure | Highest blast radius — full DB bypass of RLS |
| Firebase service account | Annually | Can mint custom tokens; treat as equivalent to service-role |
| RevenueCat webhook secret | Annually | Rotate with the webhook endpoint |
| OpenAI / Twilio / Resend / Places | Annually, or on billing anomaly | Cost-abuse exposure |
| RevenueCat publishable keys | Only on project migration | Public by design; rotation is low-value |
| Apple certs / provisioning | Per Apple expiry (certs ~1yr, `.p8` non-expiring) | See `08-Disaster-Recovery.md` |

## Remediation for the `.replit` finding

**Classification: Platform configuration + operational process. Not a code
change. Not performed this phase — no platform access, and doing it wrong breaks
the dev environment.**

The values in `[userenv.shared]` are how Replit injects env vars into the dev
workspace. Deleting them from `.replit` without first setting them in Replit
Secrets would break local development immediately. The correct order is:

1. Add each value to Replit Secrets (platform UI).
2. Confirm the dev workspace still starts with `[userenv.shared]` emptied.
3. Remove the block from `.replit`, commit.
4. Treat the historical values as exposed and rotate the RevenueCat keys at the
   next convenient window — low urgency, since they are public by design.

Do **not** attempt a git-history rewrite for these. The values are publishable
identifiers; rewriting shared history to scrub non-secrets trades a real
coordination cost for negligible security gain.
