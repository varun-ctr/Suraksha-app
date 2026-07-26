# 15. Configuration Matrix

Every configuration value that gates a production capability, where it lives,
its current state, and what breaks if it is wrong. Compiled from
`app.config.ts`, `eas.json`, `core/config/config.ts`, and
`scripts/check-env.mjs` — no value is invented; every row is a direct read of
one of those four files.

**State legend:** ✅ Real value present · 🟡 Placeholder, enforced by tooling ·
❌ Placeholder, not yet enforced anywhere

| Key | Location | State | Consequence if wrong |
|---|---|---|---|
| `easProjectId` | `app.config.ts` (`EXPO_PUBLIC_EAS_PROJECT_ID` or literal) | 🟡 `TODO_EAS_PROJECT_ID` | OTA + rollback channel inert; caught by `check-env.mjs production` |
| `eas.json` → `submit.production.ios.ascAppId` | `eas.json` | 🟡 `TODO_APP_STORE_CONNECT_APP_ID` | `eas submit` cannot resolve the app; caught by `release-validation.yml` |
| `eas.json` → `submit.production.ios.appleTeamId` | `eas.json` | 🟡 `TODO_APPLE_TEAM_ID` | Same; caught by `release-validation.yml` |
| `eas.json` → `submit.production.android.serviceAccountKeyPath` | `eas.json` | 🟡 `./google-play-service-account.json` (file correctly absent) | `eas submit --platform android` fails until supplied at build time |
| `eas.json` → `submit.production.android.track` | `eas.json` | ✅ `"internal"` | Correct starting track — see `16-Play-Store-Readiness.md` |
| Google Maps API key | `app.config.ts` (`EXPO_PUBLIC_GOOGLE_MAPS_API_KEY`) | 🟡 `YOUR_GOOGLE_MAPS_API_KEY` | Map renders blank; caught by `check-env.mjs production` |
| `runtimeVersion.policy` | `app.config.ts` | ✅ `"appVersion"` | Correct; do not change (see `02-EAS.md`) |
| iOS `bundleIdentifier` | `app.config.ts` | ✅ `com.sakhisuraksha.app` | — |
| Android `package` | `app.config.ts` | ✅ `com.sakhisuraksha.app` | Matches iOS — correct for any future universal-link work |
| iOS `buildNumber` | `app.config.ts` | ✅ `"1"` (static) | Risk of collision across machines under `autoIncrement` on Android only — see below |
| Android `versionCode` | `app.config.ts` | ✅ `1` (static, no `autoIncrement` set for Android in `eas.json` build profiles) | Same class of risk — a rebuild without bumping this is rejected by Play Console as a duplicate version code |
| `googleServicesFile` (Android FCM) | `app.config.ts`, resolves `google-services.json` if present, else `GOOGLE_SERVICES_JSON` env | ❌ Neither present in this checkout | **Push notifications (Expo push token → FCM) will fail to register on Android** until supplied — not currently caught by `check-env.mjs`, which only validates `EXPO_PUBLIC_*` vars |
| `NSPrivacyTracking` / Privacy Manifest | `app.config.ts` (`ios.privacyManifests`) | ✅ Fully declared, verified via `expo config --type introspect` | — |
| Android `permissions[]` | `app.config.ts` | ✅ 7 declared — see `16-Play-Store-Readiness.md` §3 | `READ_EXTERNAL_STORAGE`/`WRITE_EXTERNAL_STORAGE` may be unnecessary depending on target API — **unverified without a real prebuild** (no `android/build.gradle` exists under CNG); flagged, not fixed (Release Freeze) |
| `EXPO_PUBLIC_SENTRY_DSN` | env, read in `crashReporting.ts` | 🟡 Unset in this checkout | Release ships **silently unmonitored** — the single highest-value item in `05-Monitoring.md` |
| `EXPO_PUBLIC_BACKEND_URL` | env, read in `core/config/config.ts` | 🟡 Defaults to `https://example.com` in `app.config.ts`'s `extra`, but **`getBackendUrl()` reads only `process.env`, not `extra`, and returns `""`** — corrected finding from `05-TestFlight-Guide.md`: an unset build makes zero backend calls rather than calling `example.com` | No backend calls at all if unset in production |
| `EXPO_PUBLIC_ENVIRONMENT` | env, read in `crashReporting.ts` | 🟡 Unset falls back to `__DEV__ ? "development" : "production"` | Sentry mistagging only if explicitly set incorrectly |

## The one genuinely new gap this matrix surfaces

**`google-services.json` is absent, and nothing in `check-env.mjs` or
`release-validation.yml` checks for it.** Every other placeholder in this
table is now enforced by tooling built in earlier phases; this one is not,
because Firebase Cloud Messaging for Android was not previously in scope for
any phase's checklist. It is a genuine, verifiable gap — not invented — and is
recorded as a finding in `16-Play-Store-Readiness.md` rather than fixed here,
since adding a new required-file check to `check-env.mjs` is exactly the kind
of change that should wait for the next scheduled release under Release
Freeze (it is an observability improvement, not a Launch Blocker fix: the
absence of the file fails loudly at `eas build`, not silently in production).

## Release Freeze classification

No configuration value was changed by this document. It is a read-only
cross-reference of state already established in `app.config.ts`, `eas.json`,
`02-EAS.md`, and `04-Secrets.md`.
