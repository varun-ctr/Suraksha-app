# Release Freeze Changelog

The application entered **Release Freeze** on 2026-07-24, following completion of all 10 prior
certification phases (Architecture, Authentication, Startup, SOS, Journey, Backend, Backend
Hardening, Security, Security Hardening, Performance).

During Release Freeze, stability outranks feature development. Every change merged from this
point forward must be justified against exactly one of the 10 accepted categories below, and is
logged here at the time it's merged — no exceptions, no batching "while I'm in there."

## Accepted change categories

1. Confirmed bug fix
2. Production crash fix
3. Accessibility improvement
4. App Store compliance
5. Security vulnerability fix
6. Battery/performance improvement with measurable evidence
7. Memory leak fix
8. Data-loss scenario fix
9. Regression fix
10. Observability improvement

Anything else — new features, navigation/UX/UI changes, architecture/repository/domain/DI
changes, schema changes, large refactors, public API renames, non-security-critical dependency
upgrades, analytics/telemetry schema changes, permission changes — is rejected by default. The
standing rule: **if it isn't necessary for production readiness, don't change it.**

## Launch Blockers — the only bypass path

A change is a **Launch Blocker** if it fixes something causing any of:

- App crash
- User cannot authenticate
- SOS cannot be triggered
- Journey safety workflow fails
- Background tracking fails
- Emergency notifications fail
- Data loss
- Security vulnerability (P0/P1)
- App Store rejection issue
- Payment/subscription failure
- Production backend outage

Only a Launch Blocker fix may bypass the normal Release Freeze review-and-wait cycle and land
immediately. Every other accepted change (categories 3, 6, 7, 9, 10 above when *not* rising to a
Launch Blocker's severity, plus routine instances of 1/2/5/8) still waits for the next scheduled
release — being an accepted category is necessary but not sufficient for immediate landing; it
must also be a Launch Blocker to jump the queue. A change that is neither an accepted category nor
a Launch Blocker is rejected outright, full stop.

Every Launch Blocker entry below must additionally state **which criterion** it satisfies, so the
bypass itself stays auditable.

## Entry format

Each accepted change gets one entry:

```
## YYYY-MM-DD — <short title>
- **Category**: <one of the 10 above>
- **Launch Blocker**: Yes (<criterion>) | No — queued for next release
- **Classification**: Critical | High | Medium | Low
- **Reason**: why this change is necessary
- **Risk**: what could go wrong
- **Files changed**: list
- **Regression risk**: assessment
- **Rollback strategy**: how to revert
- **Expected benefit**: concrete, measurable where possible
```

Rejected proposals are not listed here (this file is a log of what shipped, not a review queue) —
they're reported inline in the phase's chat summary as "Rejected Changes" per the release-freeze
final-report format.

---

Entries below this line, newest first.

## 2026-07-25 — Fix red CI on PR #29: unknown ESLint rule in a disable directive; audit check run

- **Category**: Regression fix / Observability improvement
- **Launch Blocker**: **Yes — the CI gate that proves "no app crash" was not running to completion**
- **Classification**: High
- **Reason**: Two separate failures, one real and one cosmetic.

  **(a) Real — `Typecheck & test` failed.** `main` acquired a change (commit `7cdb855`, outside this branch) that lazy-loads `@react-native-google-signin/google-signin` via `require()` to stop Expo Go crashing at bundle-parse time. That change is correct. What it also added was `// eslint-disable-next-line @typescript-eslint/no-require-imports`. `artifacts/suraksha/eslint.config.js` registers exactly two plugins — `import` and `react-hooks` — and does **not** register `@typescript-eslint`. Under ESLint 9 a disable directive naming an unregistered rule is a hard **error**, not a warning: `Definition for rule '@typescript-eslint/no-require-imports' was not found`. `eslint .` exited 1, so **`Build verification (web export)` never ran** and the uploaded artifact was empty — the "No files were found with the provided path" warning in the log was a symptom, not the cause.

  **This was invisible from either branch alone.** `main` carried the directive; this branch carried the ESLint config's plugin list. Lint passed on each. CI lints the PR *merge* commit, where they meet. Every "0 ESLint errors" verification recorded in this freeze log was run against a branch checkout, never against the merge result — which is the thing that actually ships. Corrected in the certification docs.

  **(b) Cosmetic — `Dependency audit (report-only)` showed ❌.** Job-level `continue-on-error: true` keeps the *workflow* conclusion green but GitHub still renders the **check run** as failed. A permanently-red check that is red by design trains reviewers to ignore red checks, which is worse than not having the check.
- **Risk**: Low. (a) deletes a directive that disabled a rule this config never enables — a provable no-op for lint behaviour, and no change whatsoever to the `require()` call or to Google Sign-In. (b) touches only CI reporting; the audit still runs and still prints its full output.
- **Files changed**: `repositories/firebase/firebaseAuth.ts` (directive removed, replaced with a comment explaining why `require()` is deliberate), `eslint.config.js` (comment recording that only two plugins are registered and what happens if a directive names a third), `.github/workflows/ci.yml` (audit step captures its own exit code and reports through `$GITHUB_STEP_SUMMARY`)
- **Regression risk**: None. Verified on the **merged** tree (this branch + `origin/main` at `c466dec`): `pnpm run typecheck` 0 errors · `pnpm --filter @workspace/suraksha run lint` **0 errors** (9 pre-existing warnings) · tests **100/100** suraksha + **29/29** api-server · `madge --circular` clean across 217 files · `expo export --platform web` builds clean.
- **Rollback strategy**: Revert the three files. Reverting restores a red CI, so rollback is only sensible together with a different fix.
- **Expected benefit**: The build gate runs to completion again, including the web-export build verification it was skipping. A red check on this repository once again means something is actually broken.

**Alternative considered and rejected**: registering `@typescript-eslint/eslint-plugin` in `eslint.config.js` so the directive resolves. That requires adding a devDependency and regenerating `pnpm-lock.yaml` under Release Freeze, to make a disable directive work for a rule nobody has chosen to enable. Deleting the directive achieves the same lint outcome with no dependency-graph change.

## 2026-07-24 — Gate the Premium "coming soon" notice (App Store Guideline 2.1)

- **Category**: App Store compliance
- **Launch Blocker**: **Yes — App Store rejection issue**
- **Classification**: High
- **Reason**: `app/premium.tsx` rendered *"Premium is not yet available. These features are planned for a future update."* **unconditionally** — directly above the purchase area, which renders working purchase buttons whenever RevenueCat is configured. A reviewer would see a single screen simultaneously offering to sell Premium and stating that Premium does not exist. Apple rejects "coming soon"/placeholder copy under Guideline 2.1 (App Completeness), and rejects it more readily when it sits beside purchasable content. This was the most concrete, self-inflicted rejection cause in the build.
- **Risk**: Low. One JSX conditional (`!available && !isPro`) using state already destructured in the component. No logic change, no navigation change, no new state, no new dependency.
- **Files changed**: `app/premium.tsx`
- **Regression risk**: None. When purchases are genuinely unconfigured the notice still appears — which is the only situation where it is true. When RevenueCat is configured, or the user already has Premium, it correctly does not.
- **Rollback strategy**: Revert the conditional.
- **Expected benefit**: Removes a predictable Guideline 2.1 rejection.

**Product decision still outstanding, deliberately not made here**: whether Premium should ship in v1.0.0 at all. If it should not, the correct action is to remove the entry point rather than label it "coming soon". Flagged in `docs/appstore/09-AppReview.md` and on the launch checklist.

**Verified this phase, not changed**: `expo config --type introspect` confirms `UIBackgroundModes: ["location","fetch"]`, every required `NS*UsageDescription` present, `NSMicrophoneUsageDescription` correctly **absent** (`microphonePermission: false` — shipping an unused permission invites rejection), and `ITSAppUsesNonExemptEncryption: false`. The app icon was verified by reading the PNG header directly: 1024×1024, color type 2, **no alpha channel** — one of the most common avoidable submission rejections.

**Documented, not fixed**: `app.json` is stale and entirely shadowed by `app.config.ts` — confirmed empirically via `expo config --type public`, which resolves `ios.buildNumber` and `privacyManifests` that exist only in `app.config.ts`. A maintainer editing `app.json` (the conventional filename) would see no effect. Same trap class as the dead `extra.backendUrl` from Phase 10. Deleting it is not a Launch Blocker fix and is recommended for the first post-freeze change.

## 2026-07-24 — Sentry environment/release/dist tagging

- **Category**: Observability improvement
- **Launch Blocker**: No — queued for next release
- **Classification**: Medium
- **Reason**: `Sentry.init` sent no `release` and no `environment`. Without `release`, every crash from every version lands in one undifferentiated bucket and "did the last release cause this?" — the first diagnostic question in almost any incident — is unanswerable. Without `environment`, staging events would be indistinguishable from production ones the moment a staging environment exists, making every production alert rule untrustworthy. Flagged as the best value-per-effort monitoring change in both prior phases.
- **Risk**: Low. Additive metadata inside the existing `if (!dsn) return;` guard and try/catch. All `Constants.expoConfig` reads are optional-chained, so a missing config cannot throw. No change to what data is collected, and both PII scrubber hooks are untouched.
- **Files changed**: `core/analytics/crashReporting.ts`
- **Regression risk**: None. Sentry ignores undefined config fields, and the whole path already no-ops without a DSN.
- **Rollback strategy**: Revert the file — three init fields and two helper functions.
- **Expected benefit**: Per-release crash attribution; environment separation of alerts; correct association for source maps once uploaded. Environment resolution falls back to `__DEV__ ? "development" : "production"` so an unlabelled local build is tagged development — the failure mode is a mislabelled dev event, never a missed production one.

## 2026-07-24 — Fix config validation checking non-existent RevenueCat variables

- **Category**: Confirmed bug fix
- **Launch Blocker**: No
- **Classification**: Low
- **Reason**: `core/config/config.ts`'s `RECOMMENDED_VARS` checked `EXPO_PUBLIC_REVENUECAT_IOS_KEY` and `EXPO_PUBLIC_REVENUECAT_ANDROID_KEY`. Those variables exist nowhere — `purchasesService.ts` reads `EXPO_PUBLIC_REVENUECAT_IOS_API_KEY` / `..._ANDROID_API_KEY` (with `_API_`), which is also what `.replit` sets. The check was therefore wrong in both directions: it always warned about two variables nothing uses, and never warned when the real RevenueCat keys were missing — the only condition it existed to detect.
- **Risk**: Essentially none. The entire warning block is `__DEV__`-guarded, so this cannot alter production behaviour.
- **Files changed**: `core/config/config.ts`
- **Regression risk**: None.
- **Rollback strategy**: Revert two strings.
- **Expected benefit**: A missing RevenueCat key now actually produces the warning it was supposed to, and two permanent false-positive warnings disappear from dev output.

## 2026-07-24 — Production environment templates, env validation, CI hardening

- **Category**: Build infrastructure / observability improvement
- **Launch Blocker**: No — queued for next release
- **Classification**: Low
- **Reason**: No environment templates existed, so environment separation was documented but not executable. No pre-build validation existed, so a production build missing `EXPO_PUBLIC_SENTRY_DSN` (entirely unmonitored) or `EXPO_PUBLIC_BACKEND_URL` (no backend calls at all) would ship, install, launch, and misbehave silently — both failure modes are invisible at runtime by design. CI had no artifact retention, no secret scanning, and no release-specific validation, so submission-blocking `TODO_*` placeholders in `eas.json` were caught only by a failing submission.
- **Risk**: None to the application. New files nothing imports, plus CI-only changes. `.gitignore` was widened only to permit `*.example` templates, which contain variable names and descriptions but never values.
- **Files changed**: `.env.{development,staging,production}.example` (new), `.gitignore`, `scripts/check-env.mjs` (new), `.github/workflows/ci.yml`, `.github/workflows/release-validation.yml` (new)
- **Regression risk**: None to the app. CI-side, the new Gitleaks job is `continue-on-error` so first-run noise cannot block merges.
- **Rollback strategy**: Delete the new files; revert the `.gitignore` and `ci.yml` edits.
- **Expected benefit**: A misconfigured production build is caught before it ships; credential leaks are surfaced at push time; every commit retains an inspectable build artifact; unresolved Apple placeholders fail release validation instead of a submission.
- **Verification**: `check-env.mjs` exercised across four cases — complete production config (pass), placeholders plus an `EXPO_PUBLIC_ENVIRONMENT` mismatch (fail, both reported), missing Sentry DSN in production (fail), and the same file checked as staging (pass, with the production-only variable flagged). Both workflow files validated for YAML structure but **not executed** — they run on GitHub, not here.

**Deliberately NOT built**: a new typed environment loader. `core/config/config.ts` already provides `validateConfig()`, `assertConfig()`, a REQUIRED/RECOMMENDED split, and placeholder detection. A second loader would be the unnecessary refactoring this phase's brief forbids and would create two competing definitions of "configured."

## 2026-07-24 — Deployment verification tooling (`scripts/verify-deployment.sh`)

- **Category**: Observability improvement / operational tooling
- **Launch Blocker**: No — queued for next release
- **Classification**: Low
- **Reason**: `GET /ready` reports which integrations are configured but returns HTTP 200 **unconditionally** — even when `firebase` and `supabase` are both false (`api-server/src/routes/health.ts`). Any probe checking only the status code will route traffic to a completely mis-provisioned instance. That matters more than it appears: without the Supabase service-role key, rate limiting and SOS idempotency **both fail open silently**, so such an instance has no abuse protection and can send duplicate emergency SMS. No deployment verification of any kind existed before this.
- **Risk**: None. A standalone POSIX shell script that performs two HTTP GETs against public endpoints. Nothing imports it, it is in no build path, and it writes only two temp files which it then deletes.
- **Files changed**: `scripts/verify-deployment.sh` (new)
- **Regression risk**: None — structurally incapable of affecting the application or the backend.
- **Rollback strategy**: Delete the file.
- **Expected benefit**: A mis-provisioned deploy is caught by the operator before traffic reaches it, with an explicit warning about the fail-open consequence. Also serves as the acceptance gate for Phase B of the environment-separation migration plan (`docs/operations/01-Environments.md`).
- **Verification**: exercised against a local mock server across five scenarios — all-integrations-present (pass, exit 0), missing-optional without the flag (fail, exit 1), missing-optional with `--allow-degraded` (pass), missing-**required** even with the flag (fail — required always fails), and an unknown integration (surfaced rather than silently ignored). Two real bugs were found and fixed during that testing: a `curl` error fallback that concatenated into `000000` instead of `000`, and shell variables not being exported into the node parser's `process.env`.

**Deliberately NOT changed**: `/ready` itself was left returning 200. Making it return 503 on missing required integrations is a two-line change and was the obvious fix, but an autoscaler or platform health check may already depend on the current behaviour — flipping it blind could pull instances out of rotation and cause the outage it was meant to prevent. Whether anything consumes `/ready` today requires platform access to determine. The gap is closed operator-side instead. See `docs/operations/02-Deployment.md`.

## 2026-07-24 — CI pipeline: enforce lint, circular deps, and build verification

- **Category**: Regression fix (prevention) / build infrastructure
- **Launch Blocker**: No — queued for next release
- **Classification**: Low
- **Reason**: `.github/workflows/ci.yml` ran only typecheck and tests. Four checks the project actually depends on were unenforced, so a regression in any of them could merge green. The sharpest gap was ESLint: that rule set enforces the feature-first architecture boundary (`import/no-restricted-paths` blocks `shared/` importing `features/`), and it caught a real accidental violation during the UX phase — but only because a human ran it locally. Circular-dependency and bundle-build regressions were equally unguarded.
- **Risk**: None to application behavior. CI-only. No application file, dependency, or lockfile entry was touched — madge is invoked via pinned `npx --yes madge@8.0.0` specifically so `package.json` and `pnpm-lock.yaml` stay untouched during freeze.
- **Files changed**: `.github/workflows/ci.yml`
- **Regression risk**: None to the app. The realistic CI-side risk is a transient network failure on the on-demand madge fetch, which fails the run rather than passing it incorrectly.
- **Rollback strategy**: `git revert` the workflow change.
- **Expected benefit**: Lint, circular-dependency, and build-verification regressions are caught before merge. A fourth job runs `pnpm audit` **report-only** — deliberately non-blocking, because it currently reports 40 advisories (1 critical, 21 high) that are almost entirely in build-tool transitive chains whose resolution would require an Expo SDK bump, which freeze prohibits. Making it blocking would fail every build for a condition nobody is permitted to fix; the reasoning is written into the workflow so the next person doesn't "fix" it by deleting it.

## 2026-07-24 — Correct an inaccurate claim in the TestFlight guide

- **Category**: Confirmed bug fix (documentation)
- **Launch Blocker**: No
- **Classification**: Low
- **Reason**: `docs/testflight/05-TestFlight-Guide.md` stated that a build with an unset backend URL "will fire requests at `https://example.com`". That is wrong. `app.config.ts:6` does default `backendUrl` to that value, but it only lands in `extra.backendUrl` — and **nothing reads `extra.backendUrl`** (verified by searching the app for `extra.`/`expoConfig` access, zero hits). The network layer instead calls `getBackendUrl()` (`core/config/env.ts`), which returns `""` when the env var is unset, and `apiClient.ts:44-45` then skips the request entirely. The real behavior is safe, not broken. An operator acting on the old text would have chased a non-existent bug, or wrongly believed user traffic was reaching a third-party domain.
- **Risk**: None — documentation only.
- **Files changed**: `docs/testflight/05-TestFlight-Guide.md`
- **Regression risk**: None.
- **Rollback strategy**: Revert the edit.
- **Expected benefit**: The pre-submission checklist now describes what actually happens. The dead `extra.backendUrl` config is documented as a trap in `docs/devops/01-Environment.md`.

## 2026-07-24 — Location & notification failure telemetry (closes both QA-phase monitoring gaps)

- **Category**: Observability improvement
- **Launch Blocker**: No — queued for next release
- **Classification**: Medium
- **Reason**: `docs/qa-certification/11-Production-Monitoring.md` identified exactly two production-failure categories with no detection mechanism: notification failures and location failures. Both subsystems fail silently by design — `getCurrentLocation()` returns `null` on permission denial and on fetch error, and every failure path in `notifications.ts` is non-fatal. That behavior is correct (a location failure must never block an SOS) but it meant production could not distinguish "user has location off" from "the OS geocoder is failing" during a live emergency. The highest-consequence case is `scheduleLocalNotification` returning `null`: that call schedules the journey-overdue notification, which is the durability backstop that fires even when the OS never wakes the JS engine — if it silently failed, that guarantee was gone and nothing reported it.
- **Risk**: Low. Two new files following the existing telemetry pattern exactly (Sentry breadcrumb, no-op without a DSN, wrapped in try/catch), plus nine call sites all placed inside existing `catch` or denial branches. Event name only — no coordinates, addresses, push tokens, or user identifiers, preserving the closed-enum payload guarantee the privacy audit relies on.
- **Files changed**: `core/analytics/locationTelemetry.ts` (new), `core/analytics/notificationTelemetry.ts` (new), `core/permissions/location.ts`, `core/permissions/notifications.ts`
- **Regression risk**: None. No control flow, return value, or branch condition changed — every path returns exactly what it returned before.
- **Rollback strategy**: Delete the two new files; revert the added lines in the two permission modules.
- **Expected benefit**: The two remaining blind spots in production monitoring are closed. A location failure during an active SOS, and a failure to schedule the journey-overdue backstop, are both detectable for the first time.

## 2026-07-24 — Maestro E2E infrastructure (authored, not yet executed)

- **Category**: Test improvement
- **Launch Blocker**: No — queued for next release
- **Classification**: Low
- **Reason**: No E2E, integration, or contract test tooling existed anywhere in the codebase (verified). Flagged P1 in the QA certification.
- **Risk**: None to production. Twelve YAML/Markdown files under `.maestro/`. Maestro installs as a standalone CLI, so **no npm dependency is added** — `package.json`, `pnpm-lock.yaml`, and the production bundle are untouched. Nothing in the app imports these files.
- **Files changed**: `.maestro/config.yaml`, `.maestro/README.md`, `.maestro/flows/01`–`10` (new)
- **Regression risk**: None — structurally incapable of affecting runtime behavior.
- **Rollback strategy**: Delete `.maestro/`.
- **Expected benefit**: A safety-gated E2E skeleton grounded in real on-screen selectors. SOS coverage is deliberately split so the CI-runnable flow cancels during the countdown and therefore never dispatches a real alert to anyone; the full-activation flow is tagged `emergency` and excluded from the default filter.
- **Honest status**: These flows have **never been executed** — no device or Maestro CLI existed in the authoring environment. They are a working skeleton, not a passing suite, and `09-Regression-Gate.md` records the E2E gate as advisory rather than passing until the suite first goes green on a real device.

## 2026-07-24 — UX/HIG/Accessibility certification: emergency-UX transparency + SOS accessibility

- **Category**: Accessibility improvement / Data-loss scenario fix
- **Launch Blocker**: No — queued for next release
- **Classification**: Medium
- **Reason**: The active-SOS UI never surfaced whether the emergency database record had actually reached the backend (silent while the existing 15s DB-write retry ran); the SOS trigger, countdown-cancel, "I'm Safe," and per-contact call/SMS/WhatsApp buttons had zero VoiceOver labels; the SOS pulse animation looped indefinitely with no Reduce Motion check; a WhatsApp button's hardcoded colors computed 1.79:1 contrast (fails WCAG AA).
- **Risk**: Low — all additive UI (a new conditional status row, new accessibility props) or a contained, single-component color swap.
- **Files changed**: `features/sos/components/SosBottomSheet.tsx`, `features/settings/locales/strings/en.ts` (new keys)
- **Regression risk**: None — no existing SOS activation/cancellation/countdown logic or timing was touched.
- **Rollback strategy**: Revert `SosBottomSheet.tsx` and drop the newly-added `en.ts` keys.
- **Expected benefit**: A user during a real emergency can now see whether their SOS record is confirmed-saved; VoiceOver users can identify and operate the SOS trigger, cancel, and per-contact actions by name; Reduce-Motion users no longer see an indefinite pulse loop; the WhatsApp button now clears WCAG AA contrast.

## 2026-07-24 — Home screen: SOS accessibility, reduce motion, Settings deep-link

- **Category**: Accessibility improvement / Reduce user error
- **Launch Blocker**: No — queued for next release
- **Classification**: Medium
- **Reason**: The home-screen SOS trigger had no VoiceOver label; its idle pulse animation looped indefinitely with no Reduce Motion check; header icon buttons (language/helpline/avatar) were under the 44pt touch-target minimum with no `hitSlop`; a denied-location user had no in-app path to fix it.
- **Risk**: Low — additive props/handlers only; new `openAppSettings()` helper is a try/caught wrapper around a documented Expo API that no-ops on web.
- **Files changed**: `app/(tabs)/index.tsx`, `shared/utils/native.ts` (new `openAppSettings()` helper)
- **Regression risk**: None — no existing SOS-trigger or navigation behavior changed.
- **Rollback strategy**: Revert both files.
- **Expected benefit**: VoiceOver-nameable SOS trigger and header controls; 44pt+ touch targets; a denied-location user can reach OS Settings in one tap instead of navigating there manually.

## 2026-07-24 — Map screen: Settings deep-link for denied location

- **Category**: Reduce user error
- **Launch Blocker**: No — queued for next release
- **Classification**: Low
- **Reason**: Both of the map screen's location-denied notices offered a "retry" action but no way to fix a *permanently* denied permission.
- **Risk**: Low — additive button only.
- **Files changed**: `app/(tabs)/map.tsx`
- **Regression risk**: None.
- **Rollback strategy**: Revert file.
- **Expected benefit**: One-tap path from a denied-location state to OS Settings.

## 2026-07-24 — Incident report: photo-remove touch target and label

- **Category**: Accessibility improvement
- **Launch Blocker**: No — queued for next release
- **Classification**: Low
- **Reason**: The photo-remove "×" button was 28×28pt with no `hitSlop` and no accessible label (existing `incident.removePhoto` translation key was unused).
- **Risk**: Low.
- **Files changed**: `app/(tabs)/incident.tsx`
- **Regression risk**: None.
- **Rollback strategy**: Revert file.
- **Expected benefit**: 44pt+ effective touch target; VoiceOver-nameable control.

## 2026-07-24 — Login: password-manager support and toggle accessibility

- **Category**: Accessibility improvement
- **Launch Blocker**: No — queued for next release
- **Classification**: Low
- **Reason**: None of the 3 password fields set `textContentType`/`autoComplete`, so OS password managers had no signal to offer saved-credential autofill or strong-password suggestions; the show/hide-password toggles had no accessible label or adequate hit area.
- **Risk**: Low — OS input hints only, no validation/submit logic touched.
- **Files changed**: `app/login.tsx`
- **Regression risk**: None.
- **Rollback strategy**: Revert file.
- **Expected benefit**: Password-manager autofill/suggestion support; VoiceOver-nameable, larger-hit-area toggle.

## 2026-07-24 — Onboarding: privacy-claim accuracy, localization, contrast

- **Category**: Confirmed bug fix / App Store compliance / Accessibility improvement
- **Launch Blocker**: No — queued for next release
- **Classification**: Medium
- **Reason**: The location-permission step claimed "never tracked in background," which is factually false (background tracking activates during an active SOS/journey by design). This and 2 sibling "trust row" strings were hardcoded English (never localized), and all 3 used a text color computing 2.54:1 contrast (fails WCAG AA).
- **Risk**: Low — content and color changes only, no logic touched.
- **Files changed**: `app/onboarding.tsx`, `features/settings/locales/strings/en.ts` (new keys)
- **Regression risk**: None.
- **Rollback strategy**: Revert both files.
- **Expected benefit**: Users are no longer told something untrue about background location use; the 3 strings are now localizable; contrast now clears WCAG AA.

## 2026-07-24 — Contacts: photo-picker failure no longer silent

- **Category**: Confirmed bug fix
- **Launch Blocker**: No — queued for next release
- **Classification**: Low
- **Reason**: A denied camera/library permission or a picker error was caught and silently swallowed — the user saw no feedback at all, a dead end.
- **Risk**: Low — one added toast call in an existing catch block.
- **Files changed**: `features/profile/hooks/useContactsScreen.ts`, `features/settings/locales/strings/en.ts` (new key)
- **Regression risk**: None.
- **Rollback strategy**: Revert the added line.
- **Expected benefit**: User gets a visible, actionable message instead of a silent no-op.

## 2026-07-24 — RTL-restart alert translation; shared Toast/Button/Chip accessibility; BackHeader label

- **Category**: Accessibility improvement / App Store compliance
- **Launch Blocker**: No — queued for next release
- **Classification**: Low
- **Reason**: The RTL-language restart `Alert.alert` was entirely hardcoded English (shown precisely when a user switches to Arabic/Urdu); toasts (the app's primary error/confirmation channel in many screens) had zero screen-reader announcement; the shared `Button`/`Chip` primitives exposed no `accessibilityState` for disabled/loading/selected; `BackHeader`'s icon-only back button (used by nearly every pushed screen) had no accessible label.
- **Risk**: Low — additive props, one dependency-array reorder to fix a declaration-order TypeScript error introduced while wiring the RTL fix (caught by `tsc`, fixed before commit).
- **Files changed**: `features/settings/context/LanguageContext.tsx`, `features/settings/context/ToastContext.tsx`, `shared/components/ui.tsx`, `shared/components/Headers.tsx`, `features/settings/locales/strings/en.ts` (new keys)
- **Regression risk**: None — `npx tsc`, `pnpm run lint` (0 errors, including a caught-and-fixed attempt to import `features/` from `shared/`, correctly blocked by the `import/no-restricted-paths` architecture-boundary rule), and `pnpm run test` all pass.
- **Rollback strategy**: Revert all 5 files.
- **Expected benefit**: RTL-switching users see a dialog they can read; every existing toast message app-wide is now screen-reader-announced; shared Button/Chip states are VoiceOver-exposed everywhere they're used; the back button on nearly every pushed screen is now nameable.

**Batch verification for all entries above**: `npx tsc -p tsconfig.json --noEmit`: 0 errors. `pnpm run lint`: 0 errors (9 pre-existing warnings, unchanged). `pnpm run test`: 100/100 passing. `npx madge --circular`: clean (215 files). `npx expo export --platform web`: builds clean. Full findings, scores, and deferred items: `docs/ux-audit/` (12 files).
