# 8. Launch Checklist

Five gates. Each must pass before the next begins.

---

## Gate 1 — Internal TestFlight

**Prerequisites**
- [ ] `docs/testflight/09-Regression-Gate.md` passed
- [ ] `node scripts/check-env.mjs production --env-file <path>` passes
- [ ] `release-validation.yml` green against the release commit
- [ ] `eas init` complete — otherwise no OTA and no fast rollback
- [ ] Backend deployed; `sh scripts/verify-deployment.sh <url>` exits 0
- [ ] `EXPO_PUBLIC_SENTRY_DSN` set — **verify Sentry receives an event from the
      actual build, by release tag**

**Build and distribute**
- [ ] `eas build --profile production --platform ios`
- [ ] Build appears in App Store Connect; no export-compliance prompt
- [ ] Internal testers invited (≤100, no Apple review)

**Validate**
- [ ] `02-TestFlight.md` in full on a physical device
- [ ] `03-Manual-Testing.md` on the minimum device pool
- [ ] **Record the minimum iOS version from the build**

---

## Gate 2 — External TestFlight

Requires Apple's Beta App Review — a real review that can reject.

- [ ] Everything in Gate 1 passed
- [ ] Beta App Description written, free of "coming soon" language about
      anything visible in the build
- [ ] **Demo account provided** — non-negotiable
- [ ] **Background-location justification written** — the most likely rejection
      trigger for this app
- [ ] Privacy policy URL reachable
- [ ] **Premium decision confirmed:** does it ship in v1.0.0? If not, remove the
      entry point rather than labelling it "coming soon"
- [ ] Known-issues list current
- [ ] Sandbox purchase and restore verified on a real device
- [ ] External group created, separate from internal

---

## Gate 3 — Production submission

- [ ] `04-AppStore-Checklist.md` complete
- [ ] Screenshots uploaded per `05-Screenshots.md`
- [ ] Listing per `06-StoreListing.md` — **safety-claim discipline reviewed**
- [ ] "What's New" per `07-ReleaseNotes.md`
- [ ] Age rating answered, including the **user-generated-content question** —
      community reports make this a real 1.2 obligation
- [ ] Privacy Nutrition Labels cross-checked against `ios.privacyManifests`
- [ ] Review notes complete (template below)
- [ ] **Phased release enabled** — with OTA inert and no prior build to
      re-promote, rollout percentage is the only working blast-radius control
- [ ] **Manual release** (not automatic on approval) so timing is chosen
- [ ] Submit

### Review notes template

```
Suraksha is a personal safety app. Its core features are SOS emergency
alerting and journey ("walk with me") tracking.

DEMO ACCOUNT
  Email:    <demo@example.com>
  Password: <...>

TESTING SOS WITHOUT CONTACTING ANYONE
  Tapping SOS starts a 3-second countdown with a Cancel button. Cancelling
  during the countdown sends nothing to anyone, so the flow can be reviewed
  safely. To see the full flow, add a trusted contact using a number you
  control.

BACKGROUND LOCATION
  Requested only when the user starts an SOS or a journey — never at launch.
  It shares the user's live location with the trusted contacts they explicitly
  added, for the duration of that emergency or trip only, and stops when it
  ends. Onboarding discloses this before any permission prompt.

WHAT THIS APP DOES NOT DO
  Suraksha alerts user-designated contacts. It does not contact emergency
  services automatically. A manual "Call 112" button is provided; placing the
  call is the user's action.

NOTES
  - iPhone only; iPad is not supported (supportsTablet: false).
  - Subscriptions are handled via RevenueCat.
  - Community incident reports are user-submitted and pass through a
    moderation queue.
```

---

## Gate 4 — Launch day

**T-1h**
- [ ] Alerting confirmed live by **firing a test alert**, not by reading a
      dashboard
- [ ] Sentry receiving events from the release build, confirmed by release tag
- [ ] Baseline metrics captured
- [ ] On-call identified and available
- [ ] **Rollback path named out loud.** If OTA is still inert, the answer is
      "halt the rollout and roll forward" — say it before launch, not during an
      incident

**T-0**
- [ ] Release the approved build
- [ ] Confirm live in the store
- [ ] **Install from the store on a clean device** and smoke-test the real
      released artifact
- [ ] Open the incident timeline document pre-emptively

**First hour** — someone *watches*, not "is reachable"
- [ ] Crash-free sessions ≥ 99%
- [ ] `startup_failure` / `crash_before_render` at zero
- [ ] **`sos_alert_dispatch_failed` at zero**
- [ ] `sos_db_write_failed` not elevated
- [ ] `sign_in_failure` at baseline
- [ ] Backend 5xx at baseline; `/healthz` green
- [ ] **No `rate_limit_fail_open`**
- [ ] Twilio / Resend / OpenAI spend normal
- [ ] Store reviews not reporting immediate breakage

**Abort criteria — halt the rollout immediately:** crash-free < 95%; any
`sos_alert_dispatch_failed`; sign-in broken for a reproducible cohort; crash on
launch on any device.

---

## Gate 5 — First week

**Day 1**
- [ ] Crash-free trend stable; issues-by-release shows nothing concentrated in
      the new release
- [ ] `journey_expired` / `journey_escalated` plausible against usage
- [ ] `notification_schedule_failed` at zero
- [ ] Purchases completing; webhook writing `is_premium`
- [ ] DB growth normal — confirms the pg_cron cleanup runs
- [ ] Reviews and support triaged
- [ ] Expand the rollout if clear

**Week 1**
- [ ] Crash-free ≥ 99.5% sustained
- [ ] No unexplained retention cliff
- [ ] Battery complaints reviewed against `docs/performance-audit/04-Battery.md`
- [ ] **Cost per user established** across Twilio / Resend / OpenAI / Places
- [ ] Full rollout, or hold with a stated reason
- [ ] Retrospective held
- [ ] Outstanding platform tasks completed while there is no incident pressure

---

## Go / no-go

Do **not** submit to the App Store if any of these is unresolved:

- [ ] Minimum iOS version unknown
- [ ] No demo account for review
- [ ] Background-location justification not written
- [ ] Premium ship/no-ship decision unmade
- [ ] `EXPO_PUBLIC_SENTRY_DSN` unset (release silently unmonitored)
- [ ] OTA rollback never demonstrated
- [ ] No staging environment (every test writes to production data)

The last two are infrastructure blockers carried from
`docs/production/12-Production-Readiness.md`. They do not block *TestFlight*,
but they do make a public launch materially riskier than it needs to be.
