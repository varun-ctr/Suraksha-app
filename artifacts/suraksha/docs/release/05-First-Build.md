# 5. First Build — Exact Walkthrough

This is the specific, ordered sequence for producing this project's actual
first Android Internal Testing build and first iOS TestFlight-capable build.
Every static check possible without console access has already been run;
each is listed with its real result, not an assumption.

## Pre-flight — already executed in this repository, this phase

| Check | Command | Result |
|---|---|---|
| Dependency install | `pnpm install --frozen-lockfile` | ✅ Clean |
| Typecheck | `pnpm run typecheck` | ✅ 0 errors |
| Prebuild (Android) | `expo prebuild --platform android --no-install` | ✅ Succeeds, generates a valid `AndroidManifest.xml`/`build.gradle` |
| Prebuild (iOS) | `expo prebuild --platform ios --no-install` | ✅ Succeeds, generates a valid `Info.plist`/`Expo.plist`/`Podfile`/`PrivacyInfo.xcprivacy` |
| iOS min deployment target | Read from generated `Podfile` | **15.1** |
| Env validation | `node scripts/check-env.mjs production` | ❌ Fails in this sandbox — **expected**, no real secrets exist here; confirms the tool correctly blocks an unconfigured build |

## Step-by-step: Android Internal Testing build

1. `[C]` `eas login`
2. `[C]` `eas init` — writes the real `easProjectId`
3. `[C]` Confirm secrets are set: `EXPO_PUBLIC_SUPABASE_URL`,
   `EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY`, six `EXPO_PUBLIC_FIREBASE_*`,
   `EXPO_PUBLIC_SENTRY_DSN`, `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY`,
   `EXPO_PUBLIC_REVENUECAT_ANDROID_API_KEY`, `EXPO_PUBLIC_BACKEND_URL`
4. `[C]` `eas build --profile preview --platform android`
5. **Expected result**: an installable `.apk`. Distribution is `internal`
   (`eas.json`), so EAS returns an install link/QR — no Play Console upload
   is required for this specific build to be installed and smoke-tested.
6. **First-launch expectation, from code, not assumption**: `core/config/
   config.ts`'s `validateConfig()` runs at startup and — since `__DEV__` is
   `false` in a real build — will not log warnings, but the app **will**
   render normally as long as every `REQUIRED_VARS` entry was set at build
   time via EAS secrets. If one was missed, the failure mode is a blank/error
   screen at launch, not a silent partial failure — verified by reading
   `core/config/config.ts` and `app/_layout.tsx`'s use of it.

## Step-by-step: iOS TestFlight-capable build

1. `[C]` Steps 1–3 above (same account, same secrets, plus
   `EXPO_PUBLIC_REVENUECAT_IOS_API_KEY`)
2. `[C]` `eas.json` → fill `submit.production.ios.ascAppId` and
   `.appleTeamId`
3. `[C]` `eas build --profile production --platform ios` (device build,
   required for TestFlight — `preview`'s `ios.simulator: true` produces a
   simulator build that **cannot** be uploaded to TestFlight)
4. `[C]` `eas credentials` if this is the first iOS build — EAS will offer to
   generate a Distribution certificate and provisioning profile
5. `[C]` `eas submit --profile production --platform ios`

## What the very first internal build should be used to validate

This is a pointer, not a new checklist — the exhaustive real-device
validation plan already exists at `docs/qa-certification/` and was reaffirmed
in the prior sprint's Step 6. The first build's job is narrower: confirm the
app **launches**, **authenticates**, and **the SOS button responds** on one
real device of each OS. Everything else follows once that baseline is
confirmed.

## Honesty statement

**No build was produced by this phase.** `eas build` was not invoked — it
requires an authenticated Expo account this environment does not have.
Everything above is either a static check already executed and shown with
its real result, or a `[C]`-marked step described precisely enough to run
without guessing at flag names or profile names.
