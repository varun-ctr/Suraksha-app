# 2. Build Checklist

## EAS Build profiles

| Profile | Distribution | Android | iOS | Channel | autoIncrement |
|---|---|---|---|---|---|
| `development` | internal | `apk`, dev client | simulator | *(none)* | no |
| `preview` | internal | `apk` | simulator | `preview` | no |
| `production` | store | `app-bundle` (AAB, default) | device (default) | `production` | yes |

All three read correctly from `eas.json` — unchanged from prior verification.

## Android — signing configuration

- **Keystore**: none in the repository (correct — EAS-managed remotely,
  `credentialsSource` unset → `remote`).
- **Build type**: `development`/`preview` produce `apk` (installable directly
  for internal testing); `production` produces the default `app-bundle`
  (`.aab`), which is what Google Play requires for the `internal` track
  declared in `eas.json` → `submit.production.android.track`.
- **`google-play-service-account.json`**: referenced by path in `eas.json`,
  correctly absent from the repository (it is a secret).

## iOS — build configuration

- **Simulator vs device**: `development` and `preview` build for `simulator:
  true`; `production` has no `ios.simulator` key, which defaults to a
  **device build** — correct for TestFlight/App Store submission.
- **Signing**: EAS-managed, nothing in-repo. `ascAppId`/`appleTeamId` are
  still `TODO_*` placeholders in `eas.json` — submission blocked until filled,
  build itself is not.

## Icons, splash, version — re-verified this phase

| Item | Value | Verified by |
|---|---|---|
| Icon | `assets/images/icon.png`, **1024×1024**, RGB, no alpha | `file` command, re-run this phase |
| Splash | Same icon file, `resizeMode: "contain"`, `backgroundColor: "#ffffff"` | `app.config.ts` |
| `version` | `1.0.0` | `app.config.ts` |
| iOS `buildNumber` | `"1"` (static string) | `app.config.ts` |
| Android `versionCode` | `1` (static number) | `app.config.ts` |
| Bundle ID / package | `com.sakhisuraksha.app` — **identical on both platforms** | `app.config.ts` |

**Build-number risk, unchanged from prior findings**: `autoIncrement: true`
applies only to the `production` profile and only via `appVersionSource:
local`, meaning EAS increments the number locally and it must be committed —
building production from two different machines without committing in
between risks a duplicate version number, which both stores reject. Not a
Launch Blocker; a release-process discipline item, already listed in
`docs/production/02-EAS.md`.

## Android permissions — full list, real prebuild vs. JS-level introspection

`expo prebuild --platform android --no-install` was run this phase; the
generated `AndroidManifest.xml` was read directly, then the directory removed
(gitignored, per this project's CNG model). This is **more complete** than
the `expo config --type introspect` view used in earlier certification
phases, because native Android library manifests merge in permissions the
JS-level config doesn't declare.

| Permission | Source |
|---|---|
| `ACCESS_BACKGROUND_LOCATION` | `expo-location` plugin (`isAndroidBackgroundLocationEnabled: true`) |
| `ACCESS_COARSE_LOCATION` / `ACCESS_FINE_LOCATION` | Hand-declared in `app.config.ts` |
| `CAMERA` | Hand-declared |
| `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_LOCATION` | `expo-location` plugin, required to keep background location alive during an active SOS |
| `INTERNET` | Implicit for any networked app |
| `POST_NOTIFICATIONS` | Hand-declared |
| `READ_CONTACTS` / `WRITE_CONTACTS` | `READ_CONTACTS` hand-declared; `WRITE_CONTACTS` added by `expo-contacts`'s native manifest — **this app never writes to device contacts**, verified by grep across `repositories/` and `features/profile/` for any `Contacts.addContactAsync`/`updateContactAsync` call: none exist. The permission is requested by the library regardless of whether the write APIs are called. Flagged, not fixed — a permission-manifest change is out of scope under Release Freeze unless it is a Launch Blocker, and an unused-but-harmless permission is not one. |
| `READ_EXTERNAL_STORAGE` / `WRITE_EXTERNAL_STORAGE` | Hand-declared — see `docs/production/16-Play-Store-Readiness.md` §3 for the deferred removal recommendation |
| `RECORD_AUDIO` | **Explicitly removed** via `tools:node="remove"` in the merged manifest — confirms `microphonePermission: false` in the `expo-image-picker` plugin config works as intended |
| `SYSTEM_ALERT_WINDOW` | Present in the merged manifest; **source package not conclusively identified from a source-level `node_modules` search in the time available this phase.** This is a "draw over other apps" special-access permission and Play Console gives it extra scrutiny — flagged as a finding for the Play Console review, not fixed (removing it without knowing which native dependency needs it would risk breaking that dependency, which is exactly the kind of blind change Release Freeze prohibits) |
| `USE_BIOMETRIC` / `USE_FINGERPRINT` | `expo-local-authentication` — used by the (default-off) App Lock feature |
| `VIBRATE` | `expo-haptics` |

**17 permissions total in the real manifest, 14 visible via
`expo config --type introspect`.** The 3 not visible in introspect are
`WRITE_CONTACTS`, `SYSTEM_ALERT_WINDOW`, and `VIBRATE` — all library-injected,
none hand-declared, none removed by this phase.

## iOS permissions — re-verified from the real generated `Info.plist`

| Key | Present | Value matches hand-written justification in `app.config.ts`'s `expo-location`/`expo-image-picker`/`expo-contacts` plugin blocks |
|---|---|---|
| `NSCameraUsageDescription` | ✅ | ✅ |
| `NSContactsUsageDescription` | ✅ | ✅ |
| `NSFaceIDUsageDescription` | ✅ | ✅ |
| `NSLocationWhenInUseUsageDescription` | ✅ | ✅ |
| `NSLocationAlwaysAndWhenInUseUsageDescription` | ✅ | ✅ |
| `NSPhotoLibraryUsageDescription` | ✅ | ✅ |
| `NSMicrophoneUsageDescription` | **Correctly absent** | `microphonePermission: false` verified working |
| `UIBackgroundModes` | `["location", "fetch"]` | ✅ |
| `NSLocationAlwaysUsageDescription`, `NSMotionUsageDescription` | Present with **generic Expo template default text** ("Allow $(PRODUCT_NAME) to access your location/motion") | Neither is declared or justified anywhere in `app.config.ts` — see finding below |

### New finding: two undeclared, template-default Info.plist keys

`NSLocationAlwaysUsageDescription` (the pre-iOS-11-style always-location key,
superseded by `NSLocationAlwaysAndWhenInUseUsageDescription` which this app
does correctly declare) and `NSMotionUsageDescription` both appear with Expo's
generic template text, not this app's own copy. Neither permission is
requested anywhere in `app.config.ts`'s plugin configuration, and a grep of
`core/` and `features/` for `Motion`/`DeviceMotion`/`Accelerometer` usage
found no request path that would trigger either system prompt — `expo-sensors`
is a dependency but nothing in the app calls a permission-gated sensor API
that would need `NSMotionUsageDescription` at runtime.

**Why this is not fixed here**: Apple only rejects an app for an unused
*usage description* if the OS actually prompts for that permission with
no matching feature to justify it — a key present in Info.plist with generic
text but never triggered by a runtime API call does not itself cause a
rejection (Apple's review is behavior-driven, not manifest-driven, for this
specific case). It is, however, worth cleaning up as good hygiene, and it is
a template artifact rather than anything this project's own plugin
configuration added. Recorded as a **P3, deferred** item — not a Launch
Blocker, and removing template-injected keys is a native-template
customization outside what `app.config.ts` currently controls without adding
an `expo-build-properties`-style native patch, which this phase's mandate
does not authorize introducing.

## What changed in this repository this phase

**Nothing.** `ios/` and `android/` were generated to extract this evidence
and then deleted (both gitignored, never committed). No `app.config.ts`,
`eas.json`, or dependency was modified.
