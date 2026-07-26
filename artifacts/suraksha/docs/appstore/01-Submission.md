# 1. Apple Submission Audit

Every row is **Verified** (read from the repository or resolved config),
**App Store Connect** (exists only in the console), or **Missing**.

## Metadata

| Field | Value | Status |
|---|---|---|
| App Name | `Sakhi Suraksha` | ✅ Verified (`app.config.ts`) |
| Bundle Identifier | `com.sakhisuraksha.app` | ✅ Verified |
| Version | `1.0.0` | ✅ Verified |
| Build Number | `1` | ✅ Verified — `autoIncrement: true` on the production profile will advance it |
| Slug | `sakhisuraksha` | ✅ Verified |
| URL Scheme | `sakhisuraksha` | ✅ Verified |
| Orientation | `portrait` | ✅ Verified |
| iPad support | `supportsTablet: false` | ✅ Verified — iPhone-only, deliberate |
| Apple Sign In | `usesAppleSignIn: true` | ✅ Verified |
| Export compliance | `usesNonExemptEncryption: false` | ✅ Verified — skips the per-submission prompt |
| **App Category** | — | ⚠️ **App Store Connect** — not declarable in Expo config. Recommend **Primary: Health & Fitness**, **Secondary: Navigation**. See note below. |
| **Age Rating** | — | ⚠️ **App Store Connect** — questionnaire. See `09-AppReview.md`. |
| **Privacy Policy URL** | — | ⚠️ **App Store Connect** — mandatory. In-app policy exists (`app/privacy.tsx`) but a **public URL** is required. |
| **Support URL** | — | ⚠️ **App Store Connect** — mandatory. `https://suraksha.in` is linked in-app; confirm it resolves and hosts support content. |
| **Marketing URL** | — | Optional |
| **Copyright** | — | ⚠️ **App Store Connect** — e.g. `2026 <Legal Entity Name>` |

**On category:** "Health & Fitness" is the closest fit for a personal-safety
app and is what comparable apps use. "Navigation" or "Utilities" are defensible
alternatives. This is a product decision — not one this audit should make for
you, but pick it deliberately, because category affects both discovery and which
review team sees the app.

## Assets — verified by reading the files

| Asset | Requirement | Actual | Status |
|---|---|---|---|
| App icon | 1024×1024, **no alpha channel** | `assets/images/icon.png` — 1024×1024, PNG color type 2 (RGB, no alpha) | ✅ **Verified correct** |
| Launch screen | Configured | `splash` → `icon.png`, `resizeMode: contain`, `#ffffff` | ✅ Present |
| Notification icon | Configured | `icon.png`, tint `#7C3AED` | ✅ Present |
| Android adaptive icon | Configured | `foregroundImage: icon.png` | ✅ Present (out of scope for App Store) |

**The alpha-channel check matters.** Apple rejects marketing icons containing an
alpha channel, and it is one of the most common avoidable rejections. This icon
is RGB with no alpha — verified by reading the PNG IHDR color type directly, not
assumed.

**Minor observations, not blockers:**
- The splash image is the app icon rather than a purpose-designed launch
  screen. Functional and accepted; a dedicated splash asset would look more
  polished. Cosmetic only.
- `icon.png` is 514 KB, which is large for a 1024×1024 asset. No submission
  impact.

## Config-drift hazard: `app.json` is shadowed and stale

Both `app.json` and `app.config.ts` exist. **`app.config.ts` wins** — confirmed
empirically by running `expo config --type public`, which resolved
`ios.buildNumber = 1` and `privacyManifests = true`, both of which exist *only*
in `app.config.ts`.

`app.json` is therefore dead config. It lacks the build number, every iOS
permission string, the privacy manifest, background modes, and most plugins.

**Risk:** a future maintainer edits `app.json` — the conventional Expo filename,
and the natural place to look — and their change silently does nothing. This is
the same class of trap as the dead `extra.backendUrl` found in Phase 10.

**Not deleted this phase.** Removing a config file is not a Launch Blocker fix,
and doing so without a real build to validate against is exactly the kind of
change Release Freeze exists to defer. **Recommended for the first post-freeze
change: delete `app.json`.**

## Blocking placeholders

| Location | Value | Effect |
|---|---|---|
| `eas.json` `ascAppId` | `TODO_APP_STORE_CONNECT_APP_ID` | `eas submit` cannot resolve the app |
| `eas.json` `appleTeamId` | `TODO_APPLE_TEAM_ID` | Same |
| `app.config.ts` `easProjectId` | `TODO_EAS_PROJECT_ID` | OTA + fast rollback inert |
| `app.config.ts` Maps key | `YOUR_GOOGLE_MAPS_API_KEY` | Map blank at runtime |

The first two now fail `release-validation.yml`; the latter two fail
`scripts/check-env.mjs production`. Previously none was caught before a failed
build or submission.

## Minimum OS version — still unknown

`app.config.ts` sets no `ios.deploymentTarget`, and no `ios/` directory exists
(Expo Continuous Native Generation). The effective minimum lives only in a
generated native project this repository does not contain.

**Determine before submission:**
```sh
npx expo prebuild --platform ios
grep "platform :ios" ios/Podfile     # -> platform :ios, 'X.Y'
```
Do not commit the generated `ios/` directory; CNG regenerates it.

This remains the one open App-Store-risk item that cannot be closed from the
repository alone.

## Summary

**Everything determinable from the repository is correct**: identifiers, icon
format, permission strings, privacy manifest, background modes, Apple Sign In,
export compliance. What is missing is exclusively App Store Connect metadata
(category, age rating, URLs, copyright) plus the four placeholder values — all
console work, none requiring a code change.
