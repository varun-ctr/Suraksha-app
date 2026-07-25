# 2. TestFlight Readiness Checklist

Prerequisites and process are in `docs/testflight/05-TestFlight-Guide.md`. This
is the functional acceptance checklist testers execute on a build.

## Blocking prerequisites

- [ ] `eas.json` free of `TODO_*` (enforced by `release-validation.yml`)
- [ ] `node scripts/check-env.mjs production --env-file <path>` passes
- [ ] `EXPO_PUBLIC_SENTRY_DSN` set — **without it the build is silently
      unmonitored and no tester feedback is backed by crash data**
- [ ] `eas init` complete — otherwise there is no OTA and no fast rollback
- [ ] Backend deployed; `sh scripts/verify-deployment.sh <url>` exits 0
- [ ] Demo account credentials prepared (required for external review)

## Install & lifecycle

- [ ] **Fresh install** on a device that never had the app — onboarding runs
- [ ] Launch completes; no white screen, no crash
- [ ] **Update** over a previous build — data and session survive
- [ ] **Upgrade path**: sign in on build N, install N+1, confirm still signed in
      with contacts intact
- [ ] **Delete and reinstall** — app starts clean; no orphaned local state
- [ ] Force-quit and relaunch — session persists
- [ ] Device reboot — app relaunches cleanly

## Authentication

- [ ] Email/password registration; verification email arrives
- [ ] Email/password sign-in
- [ ] **Sign in with Apple on a real device** — cannot be automated
- [ ] Google Sign In
- [ ] Email OTP: request, receive, verify, resend cooldown
- [ ] Password reset email arrives and the link works
- [ ] Sign out returns to a usable signed-out state
- [ ] Account deletion; afterwards confirm server-side rows are gone

## Purchases

- [ ] Premium screen shows **real prices**, not placeholders or an empty list
- [ ] **The "Premium is not yet available" notice does NOT appear when
      purchases are configured** — regression check for the Guideline 2.1 fix
      made this phase
- [ ] Sandbox purchase completes; entitlement unlocks immediately
- [ ] **Restore Purchases** on a fresh install recovers a prior purchase
- [ ] Cancelling the StoreKit sheet shows **no** error toast

## SOS — the critical path

Use only phone numbers **you personally control** as trusted contacts.

- [ ] SOS control visible on Home without scrolling
- [ ] Tap → countdown appears immediately; Cancel visible from the first frame
- [ ] Cancel during countdown → returns fully to idle
- [ ] Force-quit, relaunch → the cancelled SOS does **not** reappear
- [ ] Let the countdown complete → contacts receive SMS/WhatsApp
- [ ] "Saving emergency record…" resolves to "Emergency record saved"
- [ ] "I'm Safe" clears the alert
- [ ] **Airplane mode**: countdown and cancel still work; the record saves on
      reconnect
- [ ] **GPS off**: SOS still activates and the UI says location is unavailable
- [ ] Shake-to-SOS: handle the phone normally for minutes → must not fire; then
      shake deliberately 3× → must fire
- [ ] Manual Call / SMS / WhatsApp buttons work per contact
- [ ] Call 112 button opens the dialer (do **not** complete the call)

## Journey

- [ ] Start, check in, cancel
- [ ] Force-quit mid-journey → elapsed time correct on relaunch (wall-clock)
- [ ] Let a journey go overdue → grace countdown and auto-SOS escalation behave
      as described
- [ ] **4-hour backgrounded journey** — elapsed time still accurate

## Background mode

- [ ] SOS active → lock the device 5+ minutes → unlock: timer and live-tracking
      status consistent with continuous operation
- [ ] Journey active → background the app → local overdue notification fires
- [ ] Background location continues during an active SOS

## Push notifications

- [ ] Permission prompt appears at the expected point, not at launch
- [ ] Denying it does **not** break SOS or journey
- [ ] Journey-overdue local notification fires while backgrounded
- [ ] Tapping a notification opens the right screen

## Offline

- [ ] Airplane mode: app launches and SOS works
- [ ] Sakhi chat shows its offline banner with a retry, not a generic error
- [ ] Map shows a location/network notice rather than a blank screen
- [ ] Reconnect → queued SOS record persists without duplicating

## Deep links

- [ ] `sakhisuraksha://` scheme opens the app
- [ ] A live-tracking share link opens correctly in a browser
- [ ] Deep link into a signed-out app routes sensibly rather than crashing

## Crash recovery

- [ ] Force-quit during an active SOS → relaunch resumes or reconciles it
      (under 30 min → resumes; over → treated as stale)
- [ ] Force-quit during a journey → recovers with correct elapsed time
- [ ] Sentry receives events **tagged with the correct release and
      environment** — verifiable for the first time this phase

## Permissions

- [ ] Deny each permission in turn; confirm graceful degradation
- [ ] Revoke location in Settings while running → app notices
- [ ] "Open Settings" affordance actually opens Settings
- [ ] App Lock enables where biometrics exist; toasts where they do not

## Accessibility

- [ ] VoiceOver names the SOS trigger, Cancel, and "I'm Safe"
- [ ] Reduce Motion stops both pulse animations
- [ ] Largest Dynamic Type does not clip the countdown number
- [ ] Dark mode legible on every screen, including the map

## Sign-off

```
Build: ______  Tester: ______  Device/iOS: ______  Date: ______
Blocking failures: ______
Approved for:  [ ] Internal TestFlight   [ ] External TestFlight
```
