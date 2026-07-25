# 4. Secrets

## Secrets inventory

Compiled from `api-server/.env.example`, `core/config/config.ts`,
`purchasesService.ts`, and `.replit`. **No value is reproduced here.**

### Mobile app — `EXPO_PUBLIC_*` (compiled into the binary, extractable)

| Variable | Class | Required | Failure if missing |
|---|---|---|---|
| `EXPO_PUBLIC_SUPABASE_URL` | Public endpoint | All | ConfigErrorScreen |
| `EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY` | Publishable | All | ConfigErrorScreen |
| `EXPO_PUBLIC_FIREBASE_*` (6 vars) | Publishable | All | ConfigErrorScreen |
| `EXPO_PUBLIC_SENTRY_DSN` | Semi-secret | **Production** | **Silently unmonitored** |
| `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` | Restrictable | **Production** | Map blank |
| `EXPO_PUBLIC_REVENUECAT_IOS_API_KEY` | Publishable | **Production** | Purchases fail |
| `EXPO_PUBLIC_REVENUECAT_ANDROID_API_KEY` | Publishable | **Production** | Purchases fail |
| `EXPO_PUBLIC_REVENUECAT_TEST_API_KEY` | Publishable | Dev/staging | Purchases fail in dev |
| `EXPO_PUBLIC_BACKEND_URL` | Public endpoint | **Production** | **No backend calls at all** |
| `EXPO_PUBLIC_EAS_PROJECT_ID` | Identifier | **Production** | **OTA + rollback inert** |
| `EXPO_PUBLIC_ENVIRONMENT` | Identifier | All | Sentry mistags environment |
| `EXPO_PUBLIC_LIVE_TRACKER_URL` | Public endpoint | Optional | Share links break |
| `EXPO_PUBLIC_EAS_OWNER` | Identifier | Optional | Build lands in a personal account |

**Nothing prefixed `EXPO_PUBLIC_` is ever secret** — it ships inside the binary
and can be extracted from any IPA or APK. Treat every row above as public. The
security boundary is Supabase RLS and Firebase token verification, not key
secrecy.

### Backend — genuinely secret

| Variable | Blast radius | Missing behaviour |
|---|---|---|
| `SUPABASE_SERVICE_ROLE_KEY` | **Highest — bypasses every RLS policy** | Degrades; **rate limiting + SOS idempotency fail OPEN** |
| `FIREBASE_SERVICE_ACCOUNT` | Can mint custom tokens | Every authed route 401s |
| `REVENUECAT_WEBHOOK_SECRET` | Subscription state writes | Route 501s (fails closed) |
| `OPENAI_API_KEY` | Cost | `/sakhi/chat` 503 |
| `TWILIO_AUTH_TOKEN` | Cost + SMS identity | Manual SMS fallback still works |
| `RESEND_API_KEY` | Cost + email identity | OTP 503 |
| `GOOGLE_PLACES_API_KEY` | Cost | `/nearby-places` 503 |
| `SENTRY_DSN` | Low | Structured logs only |
| `SUPABASE_DB_URL` | **Full DB access** | Migrations cannot run |
| `PORT` | — | **Server refuses to boot** (only hard-fail) |

### Build/release credentials

App Store Connect API key; Apple Distribution certificate; provisioning
profile; APNs `.p8`; `google-play-service-account.json`; `EXPO_TOKEN`. **None
present in the repository — correct.** All require console access.

## Confirmed findings

**No high-privilege secret is committed.** Verified by scanning all tracked
files for private-key blocks, JWT-shaped strings, and provider key prefixes.

**`.replit` commits publishable-class values** (RevenueCat `appl_`/`goog_`/
`test_` keys, Supabase URL, Replit dev URLs). **P2, not a breach** — these ship
in every binary by design. The real costs are rotation friction (rotating now
requires a commit) and, if the repo is ever public, a free map of project
identifiers. Remediation order matters: populate Replit Secrets **first**, then
remove the block, or the dev environment breaks.

**Now detected automatically:** the Gitleaks job added this phase would have
caught these at push time (`03-CI-CD.md`).

## Rotation schedule

| Credential | Interval | Trigger | Notes |
|---|---|---|---|
| `SUPABASE_SERVICE_ROLE_KEY` | 12 months | Any suspected exposure | **Rotation window is dangerous** — while absent/wrong, rate limiting and SOS idempotency fail open. Watch Twilio/Resend spend and `rate_limit_fail_open` throughout. |
| `FIREBASE_SERVICE_ACCOUNT` | 12 months | Exposure; staff departure | Every authed route 401s until updated |
| `REVENUECAT_WEBHOOK_SECRET` | 12 months | Exposure | Rotate with the endpoint |
| `OPENAI_API_KEY` | 6 months | Billing anomaly | Set a spend cap |
| `TWILIO_AUTH_TOKEN` | 12 months | Billing anomaly | |
| `RESEND_API_KEY` | 12 months | Billing anomaly | |
| `GOOGLE_PLACES` / Maps keys | 12 months | Quota anomaly | Prefer restriction over rotation |
| `SUPABASE_DB_URL` | 12 months | Exposure | |
| Apple Distribution cert | **~12 months (hard expiry)** | Calendar | Expiry blocks all builds |
| Provisioning profile | **~12 months (hard expiry)** | Calendar | Expiry blocks all builds |
| APNs `.p8` | Never expires | Exposure | |
| App Store Connect API key | 12 months | Staff departure | |
| `EXPO_TOKEN` | 6 months | Staff departure | |
| RevenueCat publishable keys | Only on project migration | — | Public by design; rotation is low value |

**Certificate expiry is a scheduled, predictable outage** that nothing warns
about until a build fails, usually under release pressure. Put both dates in a
shared calendar with a 30-day reminder.

## Least privilege matrix

| Principal | Should access | Must NOT access |
|---|---|---|
| Mobile app | Supabase anon key + Firebase ID token (RLS-scoped) | Service role, any backend secret |
| Backend | Service role, Firebase admin, third-party keys | Apple/Play credentials |
| CI (GitHub Actions) | Nothing today | Every production secret |
| Release engineer | EAS, App Store Connect, Play Console | Supabase service role |
| Backend engineer | Replit Secrets, Supabase dashboard | Apple signing |
| On-call | Read: Sentry, Supabase, Replit logs. Write: redeploy | Service role by default |

**Verified in code:** the mobile app uses the anon/publishable key with a
Firebase ID token via the `accessToken` callback; RLS authorises on the `sub`
claim. No `SERVICE_ROLE` string exists anywhere under `artifacts/suraksha`.

**Requires platform access** (do not mark verified without it): who can read
Replit Secrets; who can trigger production EAS builds; who holds the Supabase
service-role key; who can push to `main`; whether MFA is enforced everywhere.

The service-role key deserves the tightest list of any credential here — anyone
holding it can read every user's emergency contacts and location history.

## Missing secrets checklist

Blocking a production release:

- [ ] `EXPO_PUBLIC_EAS_PROJECT_ID` — real value from `eas init`
- [ ] `ascAppId`, `appleTeamId` in `eas.json`
- [ ] App Store Connect API key registered with EAS
- [ ] `google-play-service-account.json` supplied at build time
- [ ] `EXPO_PUBLIC_SENTRY_DSN` (production) — **without it the release is blind**
- [ ] `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` — real, restricted, not the placeholder
- [ ] `EXPO_PUBLIC_BACKEND_URL` (production)
- [ ] Backend: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`,
      `FIREBASE_SERVICE_ACCOUNT`, `SENTRY_DSN`
- [ ] `REVENUECAT_WEBHOOK_SECRET`
- [ ] Spend caps on OpenAI, Twilio, Resend

Enforced by `node scripts/check-env.mjs production` and the placeholder check in
`release-validation.yml` — previously nothing caught these before a failed
build or a silently broken release.

## Secrets backup

**Currently unrecoverable if the platform account is lost.** Secrets exist only
in Replit; `.env.example` documents variable *names*, nothing records *values*.
Copy every secret into a team password manager. This costs minutes and is the
highest-value item in this document that requires no console configuration
beyond access.

## Release Freeze classification

No secret was created, moved, or rotated — all require platform access.

**Implemented:** Gitleaks scanning in CI; `check-env.mjs` blocking on missing
production secrets; `.env.*.example` templates naming every variable.

**Rejected:** removing `.replit` credentials (breaks dev unless Secrets are
populated first); git-history rewrite (publishable-class values — real
coordination cost, negligible gain).
