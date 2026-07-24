# 1. Environment Audit

## What actually exists

This repository has **one** configured environment, not three. That is the
single most important finding in this document, and everything else follows
from it.

| Environment | Status | Evidence |
|---|---|---|
| Development | **Present** | `.replit` `[userenv.shared]` supplies env vars; `eas.json` has a `development` build profile |
| Staging | **Does not exist** | No staging profile in `eas.json`, no staging env vars anywhere, no second Supabase/Firebase project referenced in any file |
| Production | **Partially configured** | `eas.json` has a `production` build profile and a `production` EAS Update channel, but its submit config still holds `TODO_*` placeholders |

There is no environment *separation* to audit, because there is only one set of
backing services. The Supabase project ID in `.replit` (`bjeevqilbqxxtdhpvqlw`)
is the only one referenced anywhere in the repo, and the backend URL points at
a Replit **dev** domain (`...pike.replit.dev/api-server`).

**Consequence, stated plainly:** running the `emergency`-tagged Maestro flow, or
any manual SOS test, currently exercises the same database that would serve real
users. The QA and TestFlight certifications both instructed testers to use "a
staging backend"; that instruction is currently unsatisfiable. This is the
highest-priority infrastructure task from this phase.

## Service inventory

| Service | How it is configured | Separation |
|---|---|---|
| **Supabase** | `EXPO_PUBLIC_SUPABASE_URL` + `SUPABASE_URL` in `.replit`; keys from platform env | One project. No dev/prod split. |
| **Firebase** | `FIREBASE_SERVICE_ACCOUNT` / `GOOGLE_APPLICATION_CREDENTIALS` / `FIREBASE_PROJECT_ID`, all from platform env (`api-server/.env.example`) | Cannot verify project count — credentials are not in the repo. Requires platform access. |
| **RevenueCat** | Publishable keys + project/app IDs in `.replit`; `REVENUECAT_WEBHOOK_SECRET` from platform env | Separate test/App-Store/Play app IDs exist (`REVENUECAT_TEST_STORE_APP_ID`, `..._APPLE_APP_STORE_APP_ID`, `..._GOOGLE_PLAY_STORE_APP_ID`) — this is the **only** service with real environment separation |
| **Google Maps** | `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY`, falls back to the literal `"YOUR_GOOGLE_MAPS_API_KEY"` (`app.config.ts:5`) | One key. Restriction posture unknown — requires GCP console access. |
| **Google Places** | `GOOGLE_PLACES_API_KEY`, backend-side | Same. |
| **Sentry** | `EXPO_PUBLIC_SENTRY_DSN` (mobile), `SENTRY_DSN` (backend) | One DSN each. No environment tagging configured in-repo. |
| **OpenAI** | `AI_INTEGRATIONS_OPENAI_API_KEY` / `OPENAI_API_KEY`, backend-side | One key. |
| **Twilio / Resend** | Backend-side, platform env | One set. |

## Build configuration

`eas.json` defines three build profiles (`development`, `preview`,
`production`) and two EAS Update channels (`preview`, `production`). The
*build* profiles are properly separated. What is not separated is what they
point at: no profile sets any `env` block, so every profile inherits whatever
environment variables the build machine has. There is no mechanism in the repo
today that would give a `preview` build a different backend than a `production`
build.

**Infrastructure change required (not a code change):** add an `env` block per
profile in `eas.json` once a staging backend exists. Doing it now would be
pointing two profiles at the same services and calling it separation.

## Do production credentials exist in development builds?

**No high-privilege credential is committed anywhere.** Verified by scanning all
tracked files for private-key blocks, JWT-shaped strings, and provider key
prefixes. The findings and their real severity are in `02-Secrets.md`.

The honest answer to the question as asked is: production credentials do not
*leak into* development builds, because there is no production/development
credential distinction to violate — one set of credentials serves everything.

## Dead configuration found

`app.config.ts:6` defines `backendUrl` with a `https://example.com` fallback and
places it in `extra.backendUrl` (line 251). **Nothing reads `extra.backendUrl`**
— verified by searching the whole app for `extra.`/`expoConfig` access, which
returned no hits. The network layer instead uses `getBackendUrl()`
(`core/config/env.ts`), which returns `""` when `EXPO_PUBLIC_BACKEND_URL` is
unset, and `apiClient.ts:44-45` then skips the request rather than issuing one.

That design is correct and deliberate — `core/config/env.ts` documents that
returning a placeholder "would fire real requests at a bogus host." The dead
`extra.backendUrl` entry is nonetheless a trap: it looks authoritative and says
`example.com`. An earlier version of `docs/testflight/05-TestFlight-Guide.md`
was misled by it and claimed builds would send traffic to `example.com`; that
claim has been corrected in place.

**Recommended (code change, deferred):** delete the unused `backendUrl` constant
and its `extra` entry. Not done this phase — it is cosmetic, touches
`app.config.ts`, and carries no operational benefit that documenting it does not
already achieve under freeze.

## Scores and gaps

| Item | State |
|---|---|
| Environment separation | **Absent** — single environment (P0 infrastructure task) |
| Secrets isolation | Adequate for high-privilege secrets; see `02-Secrets.md` |
| API endpoints | Single backend, on a Replit **dev** domain |
| Firebase projects | Cannot verify — requires platform access |
| Supabase projects | One, confirmed |
| RevenueCat | Properly separated (test / App Store / Play) |
| Maps API | One key; restriction posture requires GCP access |
| Sentry | One DSN per surface; no environment tagging |
| Build configuration | Profiles separated; targets not |
