# 8. Go / No-Go — Producing the First Builds

**Scope of this decision**: narrower than `docs/final-certification/
04-Go-NoGo.md`. That document decides whether Suraksha is ready for **public
launch** (NO — 12 conditions outstanding). This document decides whether the
repository is ready to **produce its first Android Internal Testing build and
first iOS TestFlight build** — a materially smaller bar.

## Decision: **GO** for producing first builds

## Why GO

- Every static verification possible without console access passes: 0
  typecheck errors, clean lockfile install, `expo prebuild` succeeds on both
  platforms with no errors.
- Every plugin required for the app's actual feature set (location,
  notifications, secure storage, biometrics, Apple/Google Sign-In, contacts,
  image picker, purchases, updates, router) is present and correctly
  configured — confirmed by reading the generated native manifests directly,
  not just the JS config.
- The three placeholders that block a full submission (`easProjectId`,
  `ascAppId`, `appleTeamId`) do **not** block the build step itself —
  `eas build --profile preview` needs none of them; only `eas submit` and a
  working OTA channel do.
- No code change is required to reach a buildable state. This document
  changed zero application files.

## Why not a stronger claim

- No build has actually been attempted — `eas build` cannot run without an
  authenticated account. "Should build successfully" is a static-analysis
  conclusion, not an observed result. See `06-Production-Build-Verification.md`.
- Native compilation (Gradle/Xcode) was never exercised — `expo prebuild`
  proves config generation, not that the generated project compiles.

## What would flip this to NO-GO

- A real `eas build` failing on a native dependency conflict this
  environment couldn't detect (CocoaPods version clash, Gradle plugin
  incompatibility). Nothing found here predicts this, but nothing found here
  rules it out either.
- Discovery that a required env secret cannot actually be obtained (none
  identified — every required secret maps to an existing, real third-party
  account: Firebase, Supabase, Sentry, Google Cloud, RevenueCat).

## Conditions for this narrower GO

1. `eas login` with a real Expo account
2. `eas init`
3. EAS secrets populated for the `preview` profile at minimum (does not
   require `EXPO_PUBLIC_EAS_PROJECT_ID` to be manually set — `eas init`
   handles that)
4. Run `eas build --profile preview --platform android` and
   `eas build --profile preview --platform ios`, and **read the actual build
   logs** — this document does not certify the build will succeed, only that
   nothing in the repository is known to block it from being attempted
   correctly

## Relationship to the public-launch Go/No-Go

Producing a first internal build does **not** satisfy any of the 12
conditions in `docs/final-certification/04-Go-NoGo.md` on its own — it is a
prerequisite several of them depend on (Condition 6's Maestro run, Condition
8's smoke test, and Condition 7's real SMS delivery test all need a real
build to exist first). This document's GO unblocks that work; it does not
replace it.
