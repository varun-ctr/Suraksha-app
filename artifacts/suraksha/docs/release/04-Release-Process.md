# 4. Release Process

Concrete step order from a clean checkout to a submitted build. Every command
below is real EAS/Expo CLI syntax, not invented; steps marked `[C]` require an
authenticated console/CLI session this environment does not have.

## One-time setup

```sh
cd artifacts/suraksha
eas login                                              # [C]
eas init                                                # [C] — writes the real projectId into app.config.ts's resolution path
eas secret:create --scope project --name EXPO_PUBLIC_SENTRY_DSN --value "<dsn>"          # [C]
eas secret:create --scope project --name EXPO_PUBLIC_GOOGLE_MAPS_API_KEY --value "<key>" # [C]
eas secret:create --scope project --name EXPO_PUBLIC_REVENUECAT_IOS_API_KEY --value "<key>"     # [C]
eas secret:create --scope project --name EXPO_PUBLIC_REVENUECAT_ANDROID_API_KEY --value "<key>" # [C]
eas secret:list                                         # [C] — confirm
```

## First internal builds (this session's actual mandate)

```sh
eas build --profile preview --platform android   # [C] — produces an installable .apk
eas build --profile preview --platform ios       # [C] — produces a simulator build
```

**`check-env.mjs` runs conceptually before either of these** — verified this
session by executing it directly (`node scripts/check-env.mjs production`
exits 1 with a clear missing-variable list in an environment with no secrets
set, exactly as designed). It is not currently wired as an EAS build hook;
running it manually before triggering a build is the current process until
that wiring is added (a Month-1 item, not required to produce a first
internal build).

## First device-capable iOS build (for TestFlight, not just simulator)

```sh
eas build --profile production --platform ios    # [C] — device build, needs Apple credentials
```

Requires, in order:
1. Apple Developer Team ID and an App Store Connect record — `[C]`
2. `eas.json`'s `ascAppId`/`appleTeamId` filled in (still `TODO_*`)
3. `eas credentials` to let EAS manage the Distribution certificate +
   provisioning profile, or provide your own — `[C]`

## Submission

```sh
eas submit --profile production --platform ios       # [C]
eas submit --profile production --platform android   # [C]
```

Both currently fail fast: iOS on the two `TODO_*` values in `eas.json`
(enforced additionally by `.github/workflows/release-validation.yml`, which
greps for and rejects them); Android on the absent
`google-play-service-account.json`, which is correctly never committed and
must be supplied at submit time.

## Publishing an OTA update after the first build exists

```sh
eas update --channel preview --message "<what changed>"       # [C]
eas update --channel production --message "<what changed>"    # [C]
```

**Before running this**: confirm whether the change is JS-only (safe to
publish on the current runtime version) or touches native code (requires a
new build instead) — see `03-OTA-Strategy.md`'s version-bump trap.

## Release Freeze gate

Every change proposed for inclusion in a release must already be logged in
`docs/release-freeze/CHANGELOG.md` under one of the 10 accepted categories,
or be a Launch Blocker per the 11 criteria. This process document does not
change that gate — it describes how an already-approved change ships.

## What this document does NOT cover

Rollback mechanics (`03-OTA-Strategy.md`), disaster recovery
(`docs/operations/05-Disaster-Recovery.md`), and incident response
(`docs/operations/09-Incident-Response.md`) are separate, existing documents
and are not duplicated here.
