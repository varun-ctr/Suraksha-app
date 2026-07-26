# 3. OTA Strategy

## Current wiring — verified by real prebuild output, both platforms

| | Android | iOS |
|---|---|---|
| Enabled | `expo.modules.updates.ENABLED = true` | `EXUpdatesEnabled = true` |
| Runtime version | `1.0.0` (resolved) | `1.0.0` (resolved) |
| Update URL | `https://u.expo.dev/TODO_EAS_PROJECT_ID` | same |
| Check on launch | `ALWAYS` | `ALWAYS` |
| Launch wait | `0` ms (don't block startup waiting for a check) | `0` ms |

Both platforms are wired identically and correctly. The single blocker is
`easProjectId` being a placeholder — resolved entirely by `eas init`, no code
change.

## `runtimeVersion` policy — do not change

```ts
runtimeVersion: { policy: "appVersion" }
```

This ties OTA compatibility to the marketing `version` field. A JS-only
update can only land on a binary whose `version` matches. This is the correct
policy for an app shipping native modules (maps, biometrics, location,
purchases, push) where a JS update must never assume a native API surface the
installed binary doesn't have.

**The trap, restated because it is the single most consequential fact in this
document**: bumping `version` (e.g. `1.0.0` → `1.0.1`) does not push an update
to existing users — it creates a **new runtime line**. Everyone on the old
binary stops receiving OTA updates entirely until they install a new build
from the store.

- JS-only fix for the current release → publish on the **same** runtime
  version, do not bump `version`.
- Native change → bump `version`, ship a new binary through the store.

## Channel → branch mapping

| Channel | Build profile | Update command (once `eas init` has run) |
|---|---|---|
| `preview` | `preview` | `eas update --channel preview` |
| `production` | `production` | `eas update --channel production` |

`development` has no channel — correct, a dev client loads from the local
Metro packager, never from a published update.

## Rollback compatibility

OTA is this app's only sub-hour remediation path for a JS-only defect —
there is no prior production build to re-promote to, since none has ever
been produced. Two facts, verified rather than assumed:

1. **`eas update --channel <channel> --republish` / rollback to embedded**
   are the two standard EAS rollback mechanisms. Both require the channel to
   have published at least one update — impossible until `eas init` runs and
   at least one `eas update` succeeds.
2. **Nothing in this repository or its CI publishes updates automatically.**
   There is no `eas update` step in `.github/workflows/ci.yml` or
   `release-validation.yml` — publishing is a manual, deliberate action,
   which is the correct posture for a first release (auto-publish-on-merge
   would be a genuine safety risk for an app with no staging environment yet,
   per Condition 1).

## What rollback looks like today vs. after `eas init`

| Scenario | Today | After `eas init` + one successful `eas update` |
|---|---|---|
| Bad JS-only release | No mechanism — must ship a full new build through App Store/Play review | `eas update --channel production --republish` targeting the last-known-good update — minutes, not days |
| Bad native release | Same in both cases — a native defect always requires a new store build; OTA cannot fix native code | Unchanged |

## Release Freeze classification

No configuration changed. `runtimeVersion.policy` was reviewed again this
phase and confirmed correct — changing it is explicitly out of scope, as it
alters build/update compatibility behavior with no way to validate the change
without a real build.
