# 9. Release Operations

## Pre-release checklist

**Code gates** — all must pass at the exact commit being released
(`docs/testflight/09-Regression-Gate.md`):

- [ ] `npx tsc -p tsconfig.json --noEmit` → 0 errors
- [ ] `pnpm --filter @workspace/suraksha run lint` → 0 errors
- [ ] `npx madge --circular --extensions ts,tsx .` → clean
- [ ] `pnpm -r --if-present run test` → all passing
- [ ] `npx expo export --platform web` → succeeds
- [ ] CI green on the release commit

**Configuration** — the failure mode here is silent, so verify rather than assume:

- [ ] `EXPO_PUBLIC_SENTRY_DSN` set — **without it the app is entirely unmonitored
      and nothing warns** (`06-Monitoring.md`)
- [ ] `EXPO_PUBLIC_BACKEND_URL` set — unset means the app silently makes no
      backend calls
- [ ] `EXPO_PUBLIC_SUPABASE_URL` + publishable key set
- [ ] `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` set (not the `YOUR_…` placeholder)
- [ ] RevenueCat platform keys set
- [ ] `easProjectId` real, not `TODO_EAS_PROJECT_ID`
- [ ] `eas.json` `ascAppId` / `appleTeamId` real, not `TODO_*`
- [ ] Backend env complete per `api-server/.env.example`

**Platform** — each is silently skippable, which is why each is listed:

- [ ] pg_cron enabled; cleanup job scheduled and running
- [ ] `journey-deadline-check` Edge Function scheduled at `* * * * *`
- [ ] Supabase backups confirmed; PITR enabled
- [ ] Sentry alert rules configured (`06-Monitoring.md`)
- [ ] Uptime monitor pointed at `/healthz`
- [ ] Certificates valid ≥30 days

**QA:**

- [ ] `docs/testflight/04-Smoke-Test.md` on a physical device
- [ ] `docs/testflight/03-Device-Matrix.md` on the minimum pool
- [ ] Maestro `safe` suite — or explicitly recorded as not yet executed

## Go-live checklist

- [ ] Release notes written (`docs/testflight/08-Release-Notes-Template.md`)
- [ ] Known issues list current
- [ ] Version and build number correct; OTA implication understood
      (`05-Versioning.md`)
- [ ] Rollback path confirmed **and named** — do not go live believing OTA
      rollback works if `easProjectId` is still a placeholder
- [ ] Responder identified and available for the first hour
- [ ] Backend deployed and healthy *before* the app release
- [ ] **Phased rollout**, not 100% immediately

Phased rollout is emphasised because it is currently the *only* fast lever that
works: halting a phased release is available today, whereas OTA rollback is not.

## Rollback checklist

Full detail in `07-Runbooks.md` §7.9.

- [ ] Halt the phased rollout (fastest working lever)
- [ ] Assess: crash-on-launch (maximum urgency — local SOS unreachable) vs.
      degraded non-safety feature (roll forward instead)
- [ ] Re-promote a prior build if one exists
- [ ] Otherwise roll forward; request expedited review, state it is a safety app
- [ ] Record the incident and what the rollback actually cost in time

## Post-release monitoring

### First hour

Someone watches. Not "someone is reachable" — watches.

- [ ] Sentry: crash-free sessions ≥99%
- [ ] Sentry: no new issue type appearing repeatedly
- [ ] `startup_failure` / `crash_before_render` at zero
- [ ] `sos_db_write_failed` not elevated — **the signal that matters most**
- [ ] `sos_alert_dispatch_failed` at zero
- [ ] `sign_in_failure` / `otp_verify_failed` at baseline
- [ ] Backend 5xx rate at baseline; `/healthz` green
- [ ] No `rate_limit_fail_open` alerts
- [ ] Twilio/Resend/OpenAI spend not anomalous
- [ ] Store reviews not reporting an immediate breakage

**Abort criteria — halt the rollout without further debate if any of these
appear:** crash-free below 95%; any `sos_alert_dispatch_failed`; sign-in broken
for a reproducible cohort; a crash on launch on any tested device.

### First day

- [ ] Crash-free trend stable or improving
- [ ] `journey_expired` / `journey_escalated` plausible against usage
- [ ] `notification_schedule_failed` at zero — the journey-overdue backstop
- [ ] `location_permission_denied` vs `location_fetch_failed` ratio sane
      (mostly denials is normal; mostly fetch failures is not)
- [ ] Purchases completing; webhook writing `is_premium`
- [ ] DB size and `rate_limit_counters` growth normal — confirms cleanup is
      actually running
- [ ] Support inbox triaged
- [ ] Expand the phased rollout if all clear

### First week

- [ ] Crash-free ≥99.5% sustained
- [ ] No unexplained retention cliff
- [ ] Battery complaints reviewed against `docs/performance-audit/04-Battery.md`
- [ ] Cost per user established across Twilio/Resend/OpenAI/Places — the first
      real data for `11-Scalability.md`
- [ ] Full rollout, or hold with a stated reason
- [ ] Known issues updated; retro held
- [ ] Post-release: run the outstanding platform tasks from
      `08-Disaster-Recovery.md` while there is no incident pressure

## Release Freeze classification

No code change was made for this section — it is process documentation.
Everything here is **operational process**, executable without touching the
application.
