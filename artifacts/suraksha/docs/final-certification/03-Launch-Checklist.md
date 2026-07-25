# 3. Final Launch Checklist — Suraksha v1.0.0

The single consolidated checklist. Detailed procedures live in the phase docs;
this is what the committee signs against.

**Legend:** ✅ Verified · ⚠️ Console access required · 📱 Real device required ·
📊 Production traffic required · ❌ Not done

---

## Engineering

- [x] ✅ 0 TypeScript errors
- [x] ✅ 0 ESLint errors (9 pre-existing warnings, unchanged 5 phases)
- [x] ✅ 0 circular dependencies (217 files)
- [x] ✅ 100/100 unit tests passing (+ 29/29 in `api-server`)
- [x] ✅ Web export builds clean
- [x] ✅ Architecture boundary machine-enforced
- [x] ✅ **Gates re-run on the merge result**, not just the branch — see the
      correction in `07-Final-Certification.md`. The 2026-07-25 CI failure was
      only reachable on the merge; verify against it, not a branch checkout
- [ ] ⚠️ **CI green on the release commit** — re-confirm at T-24h; a red check on
      this repo now means something is genuinely broken
- [ ] 📱 **Maestro `safe` suite executed green once** — *Condition 6*
- [ ] 📱 15-minute smoke test on a physical device
- [ ] 📱 Device matrix: iPhone SE + one current iPhone
- [ ] ❌ `SafetyContext.tsx` test coverage — **accepted for v1.0.0**

## Infrastructure

- [ ] ⚠️ **Staging Supabase project created** — *Condition 1*
- [ ] ⚠️ **Staging backend deployed**; `verify-deployment.sh` exits 0
- [ ] ⚠️ `eas.json` `env` blocks per profile (after staging exists)
- [ ] ⚠️ Backend moved off the `*.replit.dev` dev domain
- [ ] ⚠️ **`eas init` complete; OTA publish + rollback demonstrated** — *Condition 2*
- [ ] ⚠️ pg_cron enabled; `SELECT * FROM cron.job;` shows the cleanup entry
- [ ] ⚠️ `journey-deadline-check` Edge Function scheduled at `* * * * *`
- [x] ✅ `scripts/verify-deployment.sh` exists and is tested
- [x] ✅ `scripts/check-env.mjs` exists and is tested

## Apple

- [ ] ⚠️ App Store Connect record created
- [ ] ⚠️ `ascAppId` and `appleTeamId` filled in `eas.json`
- [ ] ⚠️ **Minimum iOS version determined** from a prebuild — *Condition 9*
- [ ] ⚠️ App Store Connect API key registered
- [ ] ⚠️ Distribution certificate + provisioning profile valid ≥30 days
- [ ] ⚠️ Category, age rating (**incl. the UGC question**), copyright set
- [ ] ⚠️ Privacy Nutrition Labels cross-checked against the Privacy Manifest
- [ ] ⚠️ **Demo account created** — *Condition 10*
- [ ] ⚠️ **Background-location justification in review notes** — *Condition 11*
- [ ] ⚠️ Screenshots (6.7" + 6.5") uploaded
- [ ] ⚠️ Store listing published
- [x] ✅ Icon verified 1024×1024, no alpha
- [x] ✅ Permission strings specific; microphone correctly absent
- [x] ✅ `UIBackgroundModes: ["location","fetch"]` verified by introspection
- [x] ✅ Sign in with Apple present; account deletion verified server-side

## Firebase

- [ ] ⚠️ Staging project created
- [ ] ⚠️ APNs `.p8` uploaded to **each** project (push tokens are project-scoped)
- [ ] ⚠️ Auth user export scheduled
- [ ] ⚠️ MFA enforced on all console accounts
- [x] ✅ Auth-only usage confirmed (no Firestore/RTDB/Storage — verified by grep)

## Supabase

- [ ] ⚠️ **RLS applied to `journey_escalations` and `app_users`** — *Condition 5*
- [ ] ⚠️ `verify_backend_hardening.sql` re-run and passing
- [ ] ⚠️ **Backups confirmed; PITR enabled** — *Condition 4*
- [ ] ⚠️ **One restore rehearsed successfully** — *Condition 4*
- [ ] ⚠️ `get_overdue_journeys()` index added *(post-launch acceptable)*
- [ ] ⚠️ Service-role key access list restricted to the minimum
- [x] ✅ 9 ordered migrations; RLS on 8 tables; deny-all on operational tables
- [x] ✅ Mobile client uses anon key only (no service-role anywhere)

## RevenueCat

- [ ] ⚠️ Entitlement identifier confirmed (`"Suraksha Pro"`, legacy `"pro"`)
- [ ] ⚠️ Staging webhook → staging backend; distinct secret per environment
- [ ] 📱 **Sandbox purchase completed**
- [ ] 📱 **Restore Purchases verified on a fresh install**
- [ ] ❌ **Premium ship/no-ship decision** — *Condition 12*
- [x] ✅ Restore button present; auto-renewal disclosure present
- [x] ✅ Guideline 2.1 "coming soon" contradiction fixed

## Monitoring & Alerting

- [ ] ⚠️ **Sentry alert rules configured** — *Condition 3*
- [ ] ⚠️ **Each P1 rule tested by firing it** — *Condition 3*
- [ ] ⚠️ `rate_limit_fail_open` and `sos_alert_dispatch_failed` page a human
- [ ] ⚠️ Uptime monitor on `/healthz` *(post-launch acceptable)*
- [ ] ⚠️ Cost alerts: Twilio / OpenAI / Resend / Places *(post-launch)*
- [ ] ⚠️ `EXPO_PUBLIC_SENTRY_DSN` set — **without it the release is silently blind**
- [ ] 📊 Sentry confirmed receiving events **by release tag**
- [x] ✅ 50 telemetry events across 7 modules, PII-free by construction
- [x] ✅ Release/environment/dist tagging implemented

## Operations

- [ ] ⚠️ On-call responder identified and available for the first hour
- [ ] ⚠️ Escalation path tested (page yourself once)
- [ ] ⚠️ **Rollback path named out loud before launch**
- [ ] ⚠️ Secrets copied to a team vault *(post-launch acceptable)*
- [ ] ⚠️ Certificate expiry in a calendar with 30-day reminders
- [x] ✅ 14 runbooks; severity/escalation matrices; incident + postmortem templates

## Legal

- [ ] ⚠️ **Privacy Policy URL publicly reachable** (in-app policy exists; a hosted URL is required)
- [ ] ⚠️ **Support URL** confirmed to resolve and host support content
- [ ] ⚠️ Copyright holder / legal entity confirmed
- [ ] ⚠️ **UGC obligations under Guideline 1.2 assessed** — community reports are user-submitted
- [ ] ⚠️ Breach-notification obligations reviewed (app holds location history + emergency contacts)
- [x] ✅ In-app Privacy Policy and Terms exist (English + Hindi only)

## Marketing

- [ ] ⚠️ Store listing reviewed for **safety-claim discipline** — must not imply automatic emergency-services contact
- [ ] ⚠️ Screenshots show the real app, no fabricated data
- [ ] ⚠️ Launch announcement prepared
- [x] ✅ Listing copy drafted with claim constraints documented

## Support

- [ ] ⚠️ `support@suraksha.in` monitored, with an owner and response SLA
- [ ] ⚠️ **User-communication channel established** — currently none exists; needed to tell users emergency features still work when something else breaks
- [ ] ⚠️ Known-issues list published to testers
- [ ] ⚠️ Support runbook for "my SOS didn't send" — the highest-stakes ticket type
- [x] ✅ Bug-report, known-issues, and feedback templates exist

---

## Launch-day sequence

**T-24h** — All 12 conditions verified · backend stable ≥24h · release approval
signed · on-call confirmed · rollback path named

**T-1h** — Test alert fired and received · Sentry confirmed by release tag ·
baseline metrics captured · incident timeline opened pre-emptively

**T-0** — **Phased rollout, not 100%** · confirm live in store · install from
store on a clean device and smoke-test the real artifact

**T+1h** — Someone *watches*. Abort immediately if: crash-free <95%, any
`sos_alert_dispatch_failed`, sign-in broken for a reproducible cohort, or a
crash on launch.

---

## Sign-off

```
Release: v1.0.0    Commit: ______    Build: ______    Date: ______

Conditions 1-12 verified:  [ ] Yes   [ ] No — list gaps: ______

CTO ______  VP Eng ______  VP Product ______  Head of Security ______
Head of Infra ______  SRE Mgr ______  Mobile Eng Mgr ______
Incident Cmdr ______  Apple Release Mgr ______

Approved for:  [ ] Internal TestFlight  [ ] External TestFlight  [ ] Public
```
