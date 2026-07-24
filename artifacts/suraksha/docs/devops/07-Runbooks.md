# 7. Operational Runbooks

Each runbook assumes the responder has Sentry, Supabase, Replit, and Expo
access. Where a step cannot currently be performed, that is stated rather than
written as though it works.

**Standing constraint for every runbook below:** OTA rollback is currently
**non-functional** (`easProjectId` placeholder, `04-EAS.md`). Steps that would
normally say "publish an OTA rollback" are marked accordingly.

---

## 7.1 Production outage (app-wide)

**Detect:** Sentry crash spike; user reports; `/healthz` failing.

1. **Triage scope (5 min).** Is it crash, backend, or a third party? Sentry
   issue volume vs. `/healthz` vs. provider status pages.
2. **Check whether emergency features still work.** This is the first
   functional question for this app, always. SOS activation, countdown, and
   cancel are entirely local and do **not** require network or location — if the
   app launches, SOS works. Confirm before escalating panic.
3. **If the app crashes on launch:** this is the worst case, because the local
   SOS path is unreachable. Identify the offending release. Roll back (§7.9).
4. **Communicate.** Status note to testers/users. For a safety app, say plainly
   whether emergency features are affected.
5. **Post-incident:** write it up; add a regression test if the cause was
   code-level.

---

## 7.2 Backend outage (api-server on Replit)

**Detect:** `/healthz` down; `captureError` volume; OTP/Sakhi/nearby-places
failures.

**Blast radius — verified from code, and smaller than it looks:**

| Feature | Backend down? |
|---|---|
| SOS activation, countdown, cancel | ✅ Unaffected — fully local |
| SOS record persistence | ⚠️ Retries every 15s indefinitely; UI shows "Saving emergency record…" |
| SOS SMS via Twilio | ❌ Automatic dispatch fails — **manual call/SMS/WhatsApp buttons remain** |
| Journey timer & local escalation | ✅ Unaffected — wall-clock, client-side |
| Email OTP sign-in | ❌ Down |
| Sakhi chat | ❌ Down (offline fallback message shown) |
| Nearby places | ❌ Down |
| Existing sessions | ✅ Firebase auth is independent |

1. Check Replit deployment status and logs.
2. Redeploy if the process is dead. `deploymentTarget = "autoscale"` (`.replit`).
3. If Supabase is the root cause, go to §7.3.
4. **Do not tell users SOS is down** — it is not. Say automatic SMS dispatch is
   degraded and manual contact buttons work.

---

## 7.3 Supabase outage

**Detect:** DB errors in backend logs; `rate_limit_fail_open` alerts;
`sos_db_write_failed` spike.

**Critical known behavior — rate limiting fails OPEN.** When Supabase is
unreachable, `rateLimit.ts` returns `{ allowed: true }` and emits
`rate_limit_fail_open`. Simultaneously, SOS idempotency fails open. During a
Supabase outage the system therefore has **no rate limiting and no SOS dedup**:

- `/sos/alert` → uncapped Twilio spend, and **duplicate emergency SMS possible**
- `/auth/email-otp/request` → uncapped Resend spend
- `/community-reports` → uncapped writes

1. Confirm via Supabase status page.
2. **Watch Twilio and Resend spend immediately.** This is the real financial
   risk of a Supabase outage and it is easy to miss.
3. If abuse is observed, the only lever without a code change is taking the
   backend offline — which also stops automatic SOS SMS. Weigh deliberately;
   for a safety app, degraded-but-up usually beats down.
4. Client SOS/journey continue working throughout; records reconcile on
   recovery via the offline queue and idempotency keys.

---

## 7.4 Firebase outage

**Detect:** `sign_in_failure` spike; every authenticated backend route 401s.

**Blast radius:** new sign-ins fail; token refresh fails; `verifyFirebaseToken`
returns null so all authed routes 401. **Already-signed-in users with a valid
cached token keep working**, and SOS/journey remain local.

1. Confirm on Firebase status page.
2. No mitigation available — Firebase is the sole auth provider. Wait.
3. Do not deploy an auth workaround under pressure. Auth is the most dangerous
   subsystem to hot-patch.

---

## 7.5 Maps outage / quota exhaustion

**Detect:** blank map; `/nearby-places` 503s or quota errors.

**Blast radius:** map tiles and nearby-places only. SOS, journey, contacts,
alerts all unaffected — location *acquisition* is OS-level, not Google Maps.

1. Check GCP console for quota/billing. Quota exhaustion is more likely than an
   outage.
2. Raise quota or fix billing.
3. If the API key was restricted incorrectly, that is usually the cause after a
   config change.

---

## 7.6 RevenueCat outage

**Detect:** paywall shows no products; purchase/restore failures.

**Blast radius:** purchase and restore only. Existing entitlements are cached by
the SDK; premium users are not immediately downgraded. **No safety feature is
gated behind premium.**

1. Check RevenueCat status.
2. If the webhook is failing, `profiles.is_premium` goes stale — entitlement
   still resolves client-side via the SDK, so impact is limited.
3. Do not issue refunds reactively; RevenueCat reconciles on recovery.

---

## 7.7 Notification outage (APNs / FCM / Expo push)

**Detect:** `notification_token_unavailable` / `notification_token_sync_failed`
spike (added in the TestFlight phase — before that this was invisible).

**Blast radius:** push delivery. The journey-overdue **local** notification is
scheduled on-device and is unaffected by an APNs/FCM outage — that is precisely
why it exists as the durability backstop.

1. Check Expo/APNs/FCM status.
2. Confirm `notification_schedule_failed` is *not* also firing — if it is, the
   local backstop is failing too, which is a materially worse situation.
3. No user-facing action needed; SOS SMS/call dispatch does not depend on push.

---

## 7.8 Apple service outage

**Detect:** Sign in with Apple failures; App Store Connect unreachable.

**Blast radius:** Apple Sign In, TestFlight distribution, submission. Existing
users on other auth methods unaffected.

1. Check Apple's System Status page.
2. If mid-release, pause. Do not retry submissions in a loop.
3. Users can sign in with email/password or Google.

---

## 7.9 Emergency rollback

**Read `05-Versioning.md` first — the fast path is currently unavailable.**

| Path | Speed | Available today |
|---|---|---|
| OTA rollback | minutes | ❌ **No** — `easProjectId` placeholder |
| Halt phased release | minutes | ✅ Yes, if a phased rollout is in progress |
| Re-promote prior build | hours | ⚠️ Only if a prior build exists |
| Roll forward | hours–days | ✅ Always |

1. **Stop the bleeding.** Halt the phased rollout in App Store Connect / Play
   Console. This is the fastest lever that actually works today.
2. **Assess.** Crash on launch → maximum urgency (local SOS becomes
   unreachable). A degraded non-safety feature → roll forward instead.
3. **Re-promote** a prior build if one exists.
4. **Roll forward** otherwise: fix, build, request expedited review, and say it
   is a safety app — Apple does prioritise these.
5. **Afterwards:** run `eas init` so this runbook has a real fast path next
   time.

---

## 7.10 Hotfix release

1. Branch from the released tag (or `main` if untagged — no tags exist today).
2. Smallest possible change. Resist bundling.
3. Full regression gate (`docs/testflight/09-Regression-Gate.md`): tsc, lint,
   madge, tests, web export.
4. Smoke test on a physical device (`docs/testflight/04-Smoke-Test.md`).
5. **Decide OTA vs. binary — and get the version right.** JS-only fix intended
   for existing users: do **not** bump `version`, or you strand exactly the
   users you are trying to reach (`05-Versioning.md`). Native change: bump and
   ship a binary.
6. Log the change in `docs/release-freeze/CHANGELOG.md` with its Launch Blocker
   justification.
7. Phased rollout, monitor per `09-Release-Operations.md`.
