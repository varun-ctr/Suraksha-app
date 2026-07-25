# 3. CI/CD

## Implemented state

### `.github/workflows/ci.yml` — runs on every PR and push to `main`

| Job | Step | Blocking | Added |
|---|---|---|---|
| `typecheck-and-test` | Typecheck (all workspace packages) | ✅ | pre-existing |
| | Test (`pnpm -r --if-present run test` — **includes backend tests**) | ✅ | pre-existing |
| | Lint | ✅ | Phase 10 |
| | Circular dependencies (madge) | ✅ | Phase 10 |
| | Build verification (`expo export`) | ✅ | Phase 10 |
| | **Artifact upload (web export, 7-day retention)** | n/a | **this phase** |
| `secret-scan` | **Gitleaks, full history** | ⚠️ report-only | **this phase** |
| `dependency-audit` | `pnpm audit --audit-level=high` | ⚠️ report-only | Phase 10 |

**Backend tests** are covered — Task 3 lists them separately, but
`pnpm -r --if-present run test` already picks up `@workspace/api-server`'s
`node --test` suite. Adding a duplicate job would pay a second `pnpm install`
for no additional coverage.

### `.github/workflows/release-validation.yml` — manual dispatch only

New this phase. Re-runs every CI gate against a specific candidate, then adds
two checks CI does not perform:

1. **Placeholder rejection** — fails if `eas.json` still contains
   `TODO_APP_STORE_CONNECT_APP_ID` or `TODO_APPLE_TEAM_ID`. These build fine and
   fail only at submission, so catching them earlier is the point.
2. **Environment validation** — runs `check-env.mjs` for the chosen environment.

It writes a job summary listing the human next steps (build, verify deployment,
smoke test, tag, phased rollout).

**It performs no deployment.** That is deliberate and is stated in the workflow
itself, so nobody later "completes" it by bolting on a deploy step.

## No automatic deployment — by design

Task 3 requires it, and the reasoning is worth recording rather than just
complying:

- EAS build/submit needs `EXPO_TOKEN` plus Apple and Play credentials. **None
  exist** (`04-Secrets.md`). A deploy job would be permanently red.
- With OTA inert and no prior build to re-promote, rollback is currently slow
  (`08-Rollback.md`). Automatic deployment pairs badly with slow rollback.
- Store releases need human decisions anyway — phased-rollout percentage,
  release notes, timing.

## Why two gates are report-only

Both would fail today for conditions nobody is currently permitted to fix. A
gate that fails every build teaches people to ignore gates.

**Dependency audit** — 40 advisories (1 critical, 21 high), almost entirely in
build-tool transitive chains (`@expo/cli`, `vite`, `orval`,
`react-devtools-core`). Clearing them requires an Expo SDK bump, prohibited
under freeze. Two *are* in runtime chains and are called out specifically:
`fast-xml-parser` (via `firebase-admin`) and `linkify-it` (via the markdown
renderer). Neither is independently upgradable.

**Secret scan** — the credentials already committed in `.replit` (RevenueCat
publishable keys, Supabase URL) are in history. A blocking gate would fail every
build for something that cannot be fixed without a history rewrite, which is
explicitly *not* recommended for publishable-class keys (`04-Secrets.md`).

Both become blocking once their underlying condition is cleared. The reasoning
is written into each workflow so a future reader does not "fix" them by
deletion.

## Gaps that remain

| Gap | Why not closed |
|---|---|
| E2E (Maestro) in CI | Needs a device/emulator and a built binary. The suite has **never been executed**, so wiring it in would enforce a gate nobody has seen pass. |
| Native EAS build in CI | Needs signing credentials. |
| Branch protection on `main` | GitHub repository setting, not a file — **requires platform access**. |
| Required-reviewer environment gate | Same. |

## Recommended platform configuration

1. **Branch protection on `main`:** require the CI workflow, require one
   approving review, disallow force-push.
2. **GitHub Environment `production`** with a required reviewer, so any future
   release workflow blocks on human approval.
3. **Push protection / secret scanning** at the repository level — the native
   complement to the Gitleaks job.

## Release Freeze classification

- **Classification:** Accepted — build infrastructure (permitted by Task 3).
- **Reason:** No artifact retention, no secret scanning, and no release-specific
  validation existed. Placeholder values that block submission were caught only
  by a failing submission.
- **Risk:** None to the application. CI-only. No application file, dependency,
  or lockfile entry touched; madge and gitleaks run via pinned/action refs so
  `pnpm-lock.yaml` stays untouched.
- **Regression risk:** None to the app. The realistic CI-side risk is the new
  Gitleaks action being noisy on first run — mitigated by `continue-on-error`.
- **Rollback:** `git revert` the workflow changes; delete
  `release-validation.yml`.
- **Expected benefit:** Placeholders and environment gaps are caught before a
  build rather than at submission; every commit retains an inspectable build
  artifact; credential leaks are surfaced at push time.
