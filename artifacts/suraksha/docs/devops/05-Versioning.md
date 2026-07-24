# 5. Versioning Strategy

## Current state, from the repository

| Field | Value | Source |
|---|---|---|
| Marketing version | `1.0.0` | `app.config.ts:20` |
| iOS build number | `"1"` | `app.config.ts:42` |
| Android versionCode | `1` | `app.config.ts:145` |
| Version source | `local` | `eas.json` → `cli.appVersionSource` |
| Auto-increment | production profile only | `eas.json` |
| Runtime version policy | `appVersion` | `app.config.ts:27` |

## Semantic versioning

`1.0.0` is well-formed semver. No release has shipped, so there is no history to
assess adherence against — and no `CHANGELOG` tracking user-facing versions
exists (`docs/release-freeze/CHANGELOG.md` tracks freeze-era *changes*, which is
a different artifact).

Recommended interpretation for a safety app, given OTA behavior below:

| Bump | When | OTA consequence |
|---|---|---|
| **Patch** `1.0.x` | JS-only fixes | ⚠️ Still orphans OTA for prior versions — see below |
| **Minor** `1.x.0` | New user-visible capability | Same |
| **Major** `x.0.0` | Breaking change to user expectations | Same |

## The OTA coupling that governs everything here

`runtimeVersion: { policy: "appVersion" }` means **the runtime version *is* the
marketing version.** An OTA update only reaches binaries whose `version` string
matches exactly.

The practical consequence is easy to get wrong: bumping `version` from `1.0.0`
to `1.0.1` does not "release an update to everyone." It creates a *new runtime
line*. Users still on the `1.0.0` binary stop receiving OTA updates entirely
until they install a new build from the store.

So the correct mental model is:

- **JS-only fix, want it delivered fast to existing users:** do *not* bump
  `version`. Publish an OTA update on the same runtime version.
- **Native change, or a store release:** bump `version`, ship a new binary. All
  prior-version users must update through the store to keep receiving OTA.

Getting this backwards — bumping the version for a hotfix — is the single most
likely versioning mistake, and it silently strands the users the hotfix was
meant to reach.

## Build numbers

`autoIncrement: true` on the production profile handles iOS `buildNumber` and
Android `versionCode`. Both currently sit at `1` because no production build has
run.

With `appVersionSource: local`, EAS increments and writes back locally. Two
consequences worth knowing:

1. Builds run from different machines/branches can produce **colliding build
   numbers** if the incremented value is not committed. Apple rejects duplicate
   build numbers for the same version.
2. `development` and `preview` profiles do **not** auto-increment — intentional,
   since neither goes to a store.

**Recommendation (process, not code):** run production builds from one place
(CI or one designated machine) and commit the incremented values, or switch
`appVersionSource` to `remote` so EAS owns the counter. The latter is a
one-line `eas.json` change but alters build behavior, so it is deferred out of
freeze.

## Rollback strategy

Three mechanisms, in ascending cost. **Only the second and third are available
today.**

### 1. OTA rollback — fastest, currently NON-FUNCTIONAL

`eas update --branch production --message "rollback"` republishing a prior
bundle, or `eas update:rollback`. Minutes to propagate.

**Unavailable.** `easProjectId` is still `TODO_EAS_PROJECT_ID`
(`app.config.ts:13`), so `updates.url` points at a non-existent project and the
OTA channel is inert (`04-EAS.md`). Any incident plan assuming a minutes-long
rollback is currently unfounded. Making this work is the highest-value
operational fix available, and it is pure platform configuration — `eas init`.

### 2. Store rollback — slow, partially available

iOS: App Store Connect can halt a phased release and re-promote a prior build,
but **only if a prior build exists**. For a first release there is nothing to
roll back to. Android: Play Console supports halting a staged rollout.

### 3. Roll forward — always available

Fix, build, expedited review. Hours to days on iOS.

**Consequence for launch:** with OTA inert and no prior build to fall back to,
the first production release has *no* fast rollback path. That argues for a
conservative phased rollout (`09-Release-Operations.md`) rather than a
100%-immediately release.

## What is missing

| Item | Status |
|---|---|
| Version bump documented in a release process | Covered in `09-Release-Operations.md` |
| Git tags per release | **Not present** — no tags in the repo |
| User-facing CHANGELOG | **Not present** |
| Build-number collision prevention | **Not addressed** — see recommendation above |

## Release Freeze classification

No versioning change was made this phase.

- **Rejected:** switching `appVersionSource` to `remote`. Alters build behavior;
  not a freeze-appropriate change without a build to validate it against.
- **Rejected:** pre-bumping the version. Nothing has shipped.
- **Deferred to platform:** `eas init` to make OTA (and therefore fast rollback)
  functional. This is the single highest-value item in this document.
