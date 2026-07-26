# 1. EAS Setup

Verified fresh for this phase — not copied from `docs/production/02-EAS.md`,
though the two agree. Where this document adds new evidence (obtained by
actually running `expo prebuild`, not just reading config), it says so.

## Configuration files inspected

| File | Role | Status |
|---|---|---|
| `package.json` | `main: "expo-router/entry"`, `expo: ~54.0.36` | ✅ Correct |
| `app.config.ts` | **Authoritative** config — static export, evaluated by the CLI | ✅ Correct |
| `app.json` | **Dead.** Shadowed entirely by `app.config.ts` (confirmed by `expo config --type public` in a prior phase — `app.config.ts`-only fields like `ios.buildNumber` and `privacyManifests` resolve; `app.json` editing has zero effect) | ⚠️ Stale, not fixed — deletion is a Month-1 item per the roadmap, not a Launch Blocker |
| `eas.json` | Build/submit profiles | ✅ Correct, unchanged |
| `metro.config.js` | pnpm monorepo watch roots (`workspaceRoot`, dual `nodeModulesPaths`) | ✅ Correct — required for this repo's workspace layout, verified by every `expo export`/prebuild in this session succeeding |
| `babel.config.js` | `babel-preset-expo` + `unstable_transformImportMeta`, no other plugins | ✅ Correct, matches `experiments.reactCompiler: true` |

## `runtimeVersion` and `updates` — verified by actual prebuild output, not just config reading

```ts
runtimeVersion: { policy: "appVersion" }
updates: { url: `https://u.expo.dev/${easProjectId}`, fallbackToCacheTimeout: 0 }
```

Ran `expo prebuild --platform all --no-install` in this repository and read
the generated native project directly (then removed the generated
`ios/`/`android/` — both are gitignored and never committed under this
project's CNG model):

| Platform | Where the config lands | Verified value |
|---|---|---|
| Android | `AndroidManifest.xml` meta-data | `expo.modules.updates.EXPO_RUNTIME_VERSION` → `@string/expo_runtime_version`, which resolves in `res/values/strings.xml` to **`1.0.0`** — matches `version` in `app.config.ts` exactly, confirming `policy: "appVersion"` resolves correctly |
| Android | same | `expo.modules.updates.EXPO_UPDATE_URL` = `https://u.expo.dev/TODO_EAS_PROJECT_ID` — correctly wired, **inert only because the project ID is a placeholder** |
| iOS | `ios/<Target>/Supporting/Expo.plist` (**not** `Info.plist`) | `EXUpdatesRuntimeVersion` = `1.0.0`, `EXUpdatesURL` = `https://u.expo.dev/TODO_EAS_PROJECT_ID`, `EXUpdatesEnabled` = `true`, `EXUpdatesCheckOnLaunch` = `ALWAYS` |

**Both platforms wire OTA identically and correctly.** The only thing standing
between this and a working OTA channel is `easProjectId` being a real value —
purely an `eas init` outcome, zero code involved.

## A methodology correction, made explicit rather than left implicit

Prior phases verified plugin-injected config using `expo config --type
introspect`, which reads the **JS-level** config resolution. This phase ran
an actual `expo prebuild` and read the **generated native files** directly.
The two disagree on one thing: `introspect`'s reported Android permission
list (14 entries) is a subset of the real generated `AndroidManifest.xml`
(17 entries) — native Android libraries merge in permissions of their own
that the JS-level introspection does not surface. See `02-Build-Checklist.md`
for the full list and what's new in it. No prior certification was wrong
about anything it verified; it simply hadn't run the one command that shows
the complete picture. That command has now been run, once, for this repo, and
the result is recorded here rather than re-asserting the old, incomplete list.

## Channels

| Channel | Profile | Verified |
|---|---|---|
| *(none)* | `development` | Dev client, no OTA — correct by design |
| `preview` | `preview` | Internal distribution |
| `production` | `production` | Store distribution, `autoIncrement: true` |

## Signing

`eas.json` sets no `credentialsSource` — defaults to `remote` (EAS-managed).
Nothing in the repository handles signing, which is correct: `.gitignore`
excludes `*.jks`, `*.p8`, `*.p12`, `*.key`, `*.mobileprovision`, `*.pem`
(re-verified this phase).

## Release Freeze classification

**Zero files changed in this section.** Every value was already correct;
this phase adds verification depth (a real prebuild), not new configuration.
