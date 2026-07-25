# 9. Launch Checklist

## T-7 days — infrastructure

- [ ] Staging environment exists and the app points at it
      (`01-Environment-Setup.md`)
- [ ] `eas init` complete; `easProjectId` real
- [ ] **OTA publish AND rollback demonstrated end-to-end** — not assumed
- [ ] `eas.json` free of `TODO_*`
- [ ] Supabase backups confirmed; PITR enabled
- [ ] **One restore rehearsed successfully** (`07-Backups.md`)
- [ ] pg_cron enabled; `SELECT * FROM cron.job;` shows the cleanup entry
- [ ] `journey-deadline-check` Edge Function scheduled at `* * * * *`
- [ ] Sentry alert rules configured **and each P1 tested by firing it**
- [ ] Uptime monitor on `/healthz`
- [ ] Cost alerts on Twilio / OpenAI / Resend / Places
- [ ] Secrets copied into a team vault
- [ ] Certificate expiry dates in a calendar with 30-day reminders

## T-3 days — code and config

- [ ] `npx tsc -p tsconfig.json --noEmit` → 0 errors
- [ ] `pnpm --filter @workspace/suraksha run lint` → 0 errors
- [ ] `npx madge --circular --extensions ts,tsx .` → clean
- [ ] `pnpm -r --if-present run test` → all passing
- [ ] `npx expo export --platform web` → succeeds
- [ ] `node scripts/check-env.mjs production --env-file <path>` → passes
- [ ] `release-validation.yml` run against the release commit → green
- [ ] Maestro `safe` suite executed — **or explicitly recorded as never run**
- [ ] 15-minute smoke test on a physical device
- [ ] Device matrix on the minimum pool
- [ ] Minimum OS versions determined from a real build

## T-1 day — release readiness

- [ ] Release approval checklist signed
      (`docs/operations/08-Release-Process.md`)
- [ ] Backend deployed; `sh scripts/verify-deployment.sh <url>` exits 0
- [ ] Backend stable ≥24h
- [ ] Release notes written; emergency-feature changes called out explicitly
- [ ] Known-issues list current
- [ ] **Rollback path confirmed and named out loud.** If OTA is still inert, the
      answer is "halt the rollout and roll forward" — say it now, not during an
      incident.
- [ ] On-call identified and available for the first hour
- [ ] Escalation path tested — page yourself once
- [ ] Release commit tagged

## T-0 — launch day

- [ ] Alerting confirmed live by **triggering a test alert**, not by inspecting
      a dashboard
- [ ] Sentry receiving events from the release build, confirmed **by release
      tag** — now possible (`05-Monitoring.md`)
- [ ] Baseline metrics captured for comparison
- [ ] **Start a phased rollout — not 100%.** With rollback slow, the rollout
      percentage *is* the blast-radius control.
- [ ] Confirm the build is live in the store
- [ ] **Install from the store on a clean device** and smoke-test the real
      released artifact, not a preview build
- [ ] Open the incident timeline document pre-emptively — costs nothing, and the
      clock starts correctly if something happens

## First hour

Someone **watches**. Not "is reachable" — watches.

- [ ] Crash-free sessions ≥ 99%
- [ ] No new issue type appearing repeatedly
- [ ] `startup_failure` / `crash_before_render` at zero
- [ ] **`sos_db_write_failed` not elevated** — the signal that matters most
- [ ] **`sos_alert_dispatch_failed` at zero**
- [ ] `sign_in_failure` / `otp_verify_failed` at baseline
- [ ] Backend 5xx at baseline; `/healthz` green
- [ ] **No `rate_limit_fail_open`**
- [ ] Twilio / Resend / OpenAI spend not anomalous
- [ ] Store reviews not reporting immediate breakage

**Abort criteria — halt the rollout immediately, without further debate:**
crash-free below 95%; any `sos_alert_dispatch_failed`; sign-in broken for a
reproducible cohort; a crash on launch on any tested device.

## First day

- [ ] Crash-free trend stable or improving
- [ ] Issues-by-release shows nothing concentrated in the new release
- [ ] `journey_expired` / `journey_escalated` plausible against usage
- [ ] `notification_schedule_failed` at zero — the journey-overdue backstop
- [ ] `location_permission_denied` vs `location_fetch_failed` ratio sane
      (mostly denials is normal; mostly fetch failures is not)
- [ ] Purchases completing; webhook writing `is_premium`
- [ ] DB size and `rate_limit_counters` growth normal — confirms cleanup runs
- [ ] Support inbox triaged
- [ ] Expand the rollout if all clear

## First week

- [ ] Crash-free ≥ 99.5% sustained
- [ ] No unexplained retention cliff
- [ ] Battery complaints reviewed against `docs/performance-audit/04-Battery.md`
- [ ] **Cost per user established** across Twilio / Resend / OpenAI / Places —
      the first real data for capacity planning
- [ ] DB growth trend extrapolated
- [ ] Full rollout, or hold with a stated reason
- [ ] Known issues updated; retrospective held
- [ ] Outstanding platform tasks completed while there is no incident pressure

## Go / no-go

Do **not** launch publicly if any of these is unresolved:

- [ ] No staging environment (every test writes to production data)
- [ ] OTA rollback not demonstrated (no fast recovery from a bad release)
- [ ] No alerting (failures reported by users, not detected by operators)
- [ ] Backups unverified (data loss may be unrecoverable)
- [ ] `EXPO_PUBLIC_SENTRY_DSN` unset (release is silently unmonitored)

Each of these is infrastructure, not application code. The app has passed twelve
certification phases; these five are what stand between it and safe operation.
