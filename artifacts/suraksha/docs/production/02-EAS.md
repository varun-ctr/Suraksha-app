# 2. EAS Configuration

## Current `eas.json` — reviewed, deliberately unmodified

```
cli.version           >= 12.0.0
cli.appVersionSource  local
```

| Profile | Distribution | Channel | iOS | Android | autoIncrement |
|---|---|---|---|---|---|
| `development` | internal | *(none)* | simulator | apk | no |
| `preview` | internal | `preview` | simulator | apk | no |
| `production` | store | `production` | — | aab (default) | **yes** |

## Why no `env` blocks were added

Task 2 asks for completed configuration, and adding `env` blocks per profile is
the obvious move. It was **rejected**, for the same reason it was rejected in
the two prior phases: there is currently one Supabase project and one backend.
Adding

```jsonc
"preview":    { "env": { "EXPO_PUBLIC_BACKEND_URL": "https://…" } },
"production": { "env": { "EXPO_PUBLIC_BACKEND_URL": "https://…" } }
```

with both pointing at the same infrastructure would look like environment
separation while providing none — and would make the misconfiguration harder to
notice, not easier. The templates in `01-Environment-Setup.md` define exactly
what those blocks should contain the moment staging exists.

**The one-line change to make once it does:**

```jsonc
"production": {
  "channel": "production",
  "autoIncrement": true,
  "env": {
    "EXPO_PUBLIC_ENVIRONMENT": "production",
    "EXPO_PUBLIC_BACKEND_URL": "https://api.suraksha.example",
    "EXPO_PUBLIC_SUPABASE_URL": "https://<prod>.supabase.co"
    // secrets (Sentry DSN, Maps key, RevenueCat keys) belong in EAS Secrets,
    // referenced by name — never inlined here, since eas.json is committed
  }
}
```

## Placeholders — blocking, and now enforced

| Location | Value | Effect |
|---|---|---|
| `eas.json` `submit.production.ios.ascAppId` | `TODO_APP_STORE_CONNECT_APP_ID` | `eas submit` cannot resolve the app |
| `eas.json` `submit.production.ios.appleTeamId` | `TODO_APPLE_TEAM_ID` | Same |
| `app.config.ts` `easProjectId` | `TODO_EAS_PROJECT_ID` | **OTA inert** — see below |
| `app.config.ts` Maps key | `YOUR_GOOGLE_MAPS_API_KEY` | Map fails to render |
| `eas.json` `serviceAccountKeyPath` | `./google-play-service-account.json` | File correctly absent (it is a secret); must be provided at build time |

**Newly enforced this phase:** `.github/workflows/release-validation.yml` fails
if the two Apple `TODO_*` values are still present, and `check-env.mjs` rejects
`TODO_EAS_PROJECT_ID` and `YOUR_GOOGLE_MAPS_API_KEY`. Previously nothing caught
these until a build or submission failed.

## Runtime version and OTA — the most consequential finding

`app.config.ts`:
```ts
runtimeVersion: { policy: "appVersion" },
updates: { url: `https://u.expo.dev/${easProjectId}`, fallbackToCacheTimeout: 0 }
```

`policy: "appVersion"` is **correct** and should not be changed. It ties OTA
compatibility to the marketing version, so a JS bundle can never land on a
binary with incompatible native code — the right choice for an app shipping
maps, location, biometrics, and purchases.

**But with `easProjectId` unresolved, `updates.url` points at a project that
does not exist, so the OTA channel is inert.** That matters beyond feature
delivery: OTA is the *rollback mechanism* for a JS-only defect. Until `eas init`
runs, the fastest remedy for a bad JS release is a full store resubmission —
hours to days rather than minutes. Any incident plan assuming OTA rollback is
currently unfounded (`08-Rollback.md`).

### The version-bump trap

Because runtime version *is* the marketing version, bumping `version` from
`1.0.0` to `1.0.1` does not "push an update to everyone." It creates a new
runtime line. Users still on the `1.0.0` binary **stop receiving OTA updates
entirely** until they install a new build from the store.

- JS-only fix for existing users → **do not** bump `version`; publish OTA on the
  same runtime version.
- Native change or store release → bump `version`, ship a binary.

Getting this backwards strands exactly the users the hotfix was meant to reach.

## Channel strategy

| Channel | Profile | Purpose |
|---|---|---|
| *(none)* | `development` | Dev client; no OTA |
| `preview` | `preview` | Internal testing, Maestro runs |
| `production` | `production` | Store releases |

`development` having no channel is correct — a dev client should load from the
local packager, not an update channel.

## Build numbers

`autoIncrement: true` on production only, with `appVersionSource: local`, means
EAS increments and writes back locally. Two consequences:

1. Builds from different machines can produce **colliding build numbers** if the
   incremented value is not committed. Apple rejects duplicates for the same
   version.
2. `development` and `preview` do not auto-increment — correct, neither reaches
   a store.

**Recommendation (deferred):** run production builds from one designated place
and commit the increment, or switch `appVersionSource` to `remote` so EAS owns
the counter. The latter is a one-line change but alters build behaviour, so it
is out of scope under freeze.

## Signing and provisioning

Nothing about signing is in the repository, which is correct — EAS manages
credentials remotely. `.gitignore` excludes `*.jks`, `*.p8`, `*.p12`, `*.key`,
`*.mobileprovision`, `*.pem`; verified.

## Values requiring Apple Developer or Expo account access

| Value | Where to obtain |
|---|---|
| `ascAppId` | App Store Connect → App → App Information → Apple ID |
| `appleTeamId` | developer.apple.com → Membership |
| `easProjectId` | `eas init` writes it; or Expo dashboard → Project → ID |
| `EXPO_PUBLIC_EAS_OWNER` | Expo account/organisation slug |
| App Store Connect API key | App Store Connect → Users and Access → Integrations |
| `google-play-service-account.json` | Google Play Console → API access |
| iOS Distribution cert + provisioning profile | EAS-managed; verify expiry |

## Setup commands (require account access — not run here)

```sh
# Creates the EAS project and writes the real projectId.
# This single command restores OTA delivery AND the fast rollback path.
cd artifacts/suraksha
eas init

# Store secrets rather than committing them
eas secret:create --scope project --name EXPO_PUBLIC_SENTRY_DSN --value "<dsn>"
eas secret:create --scope project --name EXPO_PUBLIC_GOOGLE_MAPS_API_KEY --value "<key>"
eas secret:list

eas build --profile preview --platform all
eas build --profile production --platform all
eas submit --profile production --platform ios
```

## Release Freeze classification

**No change was made to `eas.json` or `app.config.ts` this phase.**

- **Rejected:** filling placeholders — requires real IDs from Apple, Google, and
  Expo; inventing them would be worse than leaving them visibly unfilled, and
  they are now enforced by release validation.
- **Rejected:** adding `env` blocks — premature without a second environment.
- **Rejected:** switching `appVersionSource` to `remote` — alters build
  behaviour with no build available to validate against.
