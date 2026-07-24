# 4. EAS Build Audit

## `eas.json` as it stands

```
cli.version           >= 12.0.0
cli.appVersionSource  local
```

`appVersionSource: local` means version/build numbers are read from
`app.config.ts`, not from EAS's remote store. Combined with `autoIncrement` on
the production profile, EAS increments the local value at build time.

| Profile | Distribution | Channel | iOS | Android |
|---|---|---|---|---|
| `development` | internal | — | `simulator: true` | `buildType: apk` |
| `preview` | internal | `preview` | `simulator: true` | `buildType: apk` |
| `production` | (store default) | `production` | — | — (defaults to AAB) |

Only `production` sets `autoIncrement: true`.

## Placeholders — deployment blockers

| Location | Value | Effect if shipped as-is |
|---|---|---|
| `eas.json:35` | `"ascAppId": "TODO_APP_STORE_CONNECT_APP_ID"` | `eas submit --platform ios` cannot resolve the App Store Connect app |
| `eas.json:36` | `"appleTeamId": "TODO_APPLE_TEAM_ID"` | Same |
| `app.config.ts:13` | `easProjectId` → `"TODO_EAS_PROJECT_ID"` | `updates.url` becomes `https://u.expo.dev/TODO_EAS_PROJECT_ID` — **OTA updates are inert**. The file's own comment says so. |
| `app.config.ts:5` | maps key → `"YOUR_GOOGLE_MAPS_API_KEY"` | Maps fail to render on a build without the env var |
| `eas.json:39` | `serviceAccountKeyPath: "./google-play-service-account.json"` | File is not in the repo (correctly — it is a secret). Play submission fails until it is provided at build time. |

None of these is a code defect. All are **platform configuration** items
requiring Expo/Apple/Google console access.

## The OTA finding worth emphasising

`app.config.ts:26-31` configures EAS Update:

```ts
runtimeVersion: { policy: "appVersion" },
updates: { url: `https://u.expo.dev/${easProjectId}`, fallbackToCacheTimeout: 0 }
```

With `easProjectId` still a placeholder, **the OTA channel is configured but
non-functional**. The build profiles reference `preview`/`production` channels
that no real project backs.

This matters more than a normal placeholder because OTA is the *rollback
mechanism* for a JS-only defect (`07-Runbooks.md`). Until `eas init` writes a
real project id, the fastest available remedy for a bad JS release is a full
App Store resubmission — hours-to-days rather than minutes. Any incident plan
that assumes OTA rollback is currently unfounded.

## Runtime version policy — appropriate

`policy: "appVersion"` ties OTA compatibility to the marketing version
(`1.0.0`). A JS update only reaches binaries whose `version` matches, so a JS
bundle cannot land on a binary with incompatible native code. This is the
correct policy for an app that ships native modules (maps, location, biometrics,
purchases) and should not be changed to `sdkVersion` or a fixed string.

The consequence to remember operationally: **bumping `version` in
`app.config.ts` orphans OTA delivery to all previously-installed binaries.**
Users on the old version stop receiving JS updates for that line. Plan version
bumps accordingly.

## Signing and provisioning

Nothing about signing exists in the repository, which is correct. EAS manages
credentials remotely by default. `.gitignore` (app-level) excludes `*.jks`,
`*.p8`, `*.p12`, `*.key`, `*.mobileprovision`, `*.pem` — verified.

**Requires platform access to verify:** whether an iOS Distribution certificate
and provisioning profile exist in the Expo account, their expiry dates, and
whether an App Store Connect API key is registered for automated submission. See
`08-Disaster-Recovery.md` for why certificate expiry is a scheduled-outage risk
rather than a one-off setup task.

## Bundle identifiers

- iOS: `com.sakhisuraksha.app` (`app.config.ts:41`)
- Android: `com.sakhisuraksha.app` (`app.config.ts:144`)
- Expo slug: `sakhisuraksha`; `owner` from `EXPO_PUBLIC_EAS_OWNER`, else undefined

Matching identifiers across platforms is fine. `owner` being undefined when the
env var is unset means the build targets the *authenticated user's* personal
account — worth pinning explicitly once the org is known, otherwise builds run
by different people can land in different Expo accounts.

## Missing profile configuration

No profile defines an `env` block. Every build therefore inherits the build
machine's environment. There is no mechanism in the repo that would give a
`preview` build a different backend than a `production` build.

**Not added this phase.** Adding `env` blocks now would mean pointing two
profiles at the same Supabase project and the same Replit dev backend and
calling it separation. The prerequisite is a real staging environment
(`01-Environment.md`, P0 infrastructure task); the `eas.json` change is trivial
once that exists.

## Release Freeze classification

No change was made to `eas.json` or `app.config.ts` this phase.

- **Rejected:** filling placeholder values. They require real IDs from Apple,
  Google, and Expo consoles — inventing them would be worse than leaving them
  visibly unfilled.
- **Rejected:** adding per-profile `env` blocks. Premature without a second
  environment to point at.
- **Rejected:** removing the dead `extra.backendUrl`. Cosmetic; documented in
  `01-Environment.md` instead.
