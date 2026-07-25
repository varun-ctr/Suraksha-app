# 4. GO / NO-GO Decision — Suraksha v1.0.0

**Date:** 2026-07-25 · **Commit:** `3d2def6`

---

# DECISION: **GO WITH CONDITIONS**

---

## Why not NO GO

A NO-GO would assert the product is not fit to launch. The evidence does not
support that.

- **Zero application defects block launch.** Sixteen phases found real bugs and
  fixed them. The current build has no known defect in any critical path.
- Verified on the **merge of this branch with `main`**: 0 TypeScript errors,
  0 ESLint errors, 0 circular dependencies across 217 files, 100/100 tests
  passing (+29/29 in `api-server`), clean web export. Earlier phases verified
  the branch alone; that distinction caused one real CI failure and is
  documented in `07-Final-Certification.md`.
- The core safety architecture is genuinely sound. **SOS activation, countdown,
  and cancellation are entirely client-local** — no network, no GPS fix
  required. Most infrastructure failures do not touch the feature that matters
  most.
- Every remaining blocker is console configuration or a product decision.
  **None requires an engineer to write code.**

Blocking a launch that needs days of console work, not months of engineering,
would be the wrong call.

## Why not GO

An unconditional GO would assert we can operate this in production. We cannot
yet demonstrate that.

- **No environment separation.** Every SOS test writes to the table that would
  hold real emergencies.
- **No working rollback.** OTA is inert and no prior build exists to re-promote.
  For a first release, the plan is "halt the phased rollout and wait for Apple."
- **No alerting.** 50 telemetry events emit and nothing watches them. The first
  production failure would be reported by a user.
- **Backups never restored.** RPO is unknown.

Individually survivable. Together they mean **the first production incident
would be handled with no safety net** — in an app someone may be using during an
actual emergency. That is the specific combination this committee will not
approve.

---

## Conditions

### MUST COMPLETE BEFORE LAUNCH — 12 conditions

**Infrastructure (4)**

| # | Condition | Owner | Evidence |
|---|---|---|---|
| 1 | **Staging environment exists** — separate Supabase project + backend; app points at it | Head of Infra | `[C]` |
| 2 | **`eas init` complete; OTA publish *and* rollback demonstrated end-to-end** | Head of Infra | `[C]` |
| 3 | **Sentry alerting live**, with `sos_alert_dispatch_failed` and `rate_limit_fail_open` paging a human — **verified by firing a test alert**, not by inspecting a dashboard | SRE Manager | `[C]` |
| 4 | **Supabase backups confirmed, PITR enabled, one restore rehearsed** with `verify_backend_hardening.sql` passing | Head of Infra | `[C]` |

**Security (1)**

| # | Condition | Owner | Evidence |
|---|---|---|---|
| 5 | **RLS applied to `journey_escalations` and `app_users`**; harness re-run | Head of Security | `[C]` |

**Validation (3)**

| # | Condition | Owner | Evidence |
|---|---|---|---|
| 6 | **Maestro `safe` suite executed green at least once** on a real device | Mobile Eng Mgr | `[D]` |
| 7 | **Emergency delivery validated end-to-end** — trigger a real SOS to tester-owned numbers and confirm SMS/WhatsApp arrive | Mobile Eng Mgr | `[D]` |
| 8 | **15-minute smoke test + device matrix** on at least iPhone SE and one current iPhone | Mobile QA | `[D]` |

**App Store (3)**

| # | Condition | Owner | Evidence |
|---|---|---|---|
| 9 | **Minimum iOS version determined** from a real prebuild | Apple Release Mgr | `[C]` |
| 10 | **Demo account created** and in review notes | Apple Release Mgr | `[C]` |
| 11 | **Background-location justification written** into review notes | Apple Release Mgr | `[C]` |

**Product (1)**

| # | Condition | Owner | Evidence |
|---|---|---|---|
| 12 | **Premium ship/no-ship decision made.** If no, remove the entry point rather than label it "coming soon" | VP Product | `[V]` |

**Additionally, and non-negotiably:** launch with a **phased rollout**, not
100%. With rollback slow even after condition 2, the rollout percentage is the
primary blast-radius control.

### CAN COMPLETE AFTER LAUNCH — 10 items

| # | Item | Target | Rationale |
|---|---|---|---|
| 13 | pg_cron verification + Edge Function scheduling | Week 1 | Degradation is gradual, not immediate |
| 14 | Uptime monitor on `/healthz` | Week 1 | Condition 3's alerting covers the acute case |
| 15 | Hard spend caps on OpenAI/Twilio/Resend | Week 1 | Cost, not safety |
| 16 | Secrets copied to a team vault | Week 1 | Continuity, not launch |
| 17 | Release tagging adopted | Week 1 | Improves the *next* incident |
| 18 | `get_overdue_journeys()` index | Month 1 | Bites at ~10K users |
| 19 | `SafetyContext.tsx` test coverage | Q1 | Needs new test infrastructure |
| 20 | Login-screen localisation | v1.1 | Cosmetic in a 28-locale app |
| 21 | Audit logging | Q1 | Forensics, not correctness |
| 22 | UGC / Guideline 1.2 formal assessment | Before external TestFlight | Not before *internal* |

---

## Staged approval

This committee approves the following **now**, without further review:

**✅ Internal TestFlight — APPROVED**, conditional only on `eas init`, a passing
`check-env.mjs production`, and confirmed Sentry ingestion from the real build.
Testers must be explicitly told they are exercising **production data** and that
a bad build cannot be rolled back quickly.

**⏸ External TestFlight — HOLD** until conditions 9, 10, 11, 12 and item 22.

**⏸ Public launch — HOLD** until all 12 must-complete conditions.

---

## What would change this decision

**To NO GO:** discovery of an application defect in the SOS or journey path;
evidence that emergency SMS delivery does not work on real hardware (condition
7); or an App Store rejection revealing a design-level problem.

**To unconditional GO:** all 12 conditions met, plus one clean week of internal
TestFlight with no P0.

---

## Committee sign-off

| Role | Position |
|---|---|
| CTO | GO WITH CONDITIONS |
| VP Engineering | GO WITH CONDITIONS — automation gap accepted for v1.0.0 |
| VP Product | GO WITH CONDITIONS — owns condition 12 |
| Head of Security | GO WITH CONDITIONS — condition 5 is non-negotiable |
| Head of Infrastructure | GO WITH CONDITIONS — owns 1, 2, 4 |
| SRE Manager | GO WITH CONDITIONS — **will not support an on-call rotation without condition 3** |
| Mobile Engineering Manager | GO WITH CONDITIONS — owns 6, 7 |
| Incident Commander | GO WITH CONDITIONS — conditions 2 and 3 are prerequisites for responding to anything |
| Apple Release Manager | GO WITH CONDITIONS — owns 9, 10, 11 |

**Unanimous.**

The dissent worth recording: the SRE Manager's position that alerting is a
precondition for on-call, not an enhancement. Asking someone to carry a pager
for a system that cannot page them is not a rotation.
