# 17. Phase A — Production Infrastructure Setup & Certification

**Date:** 2026-07-26 · **Branch:** `claude/feature-first-architecture-l633b1`
(commit `114a1c4` at time of writing)

## What this phase actually is

Twelve phases were requested — EAS, Environment Separation, Firebase,
Supabase, Google Cloud, RevenueCat, Apple Developer, Google Play Console,
Monitoring, Deployment Validation, Risk Assessment, and twelve deliverables.

**Eleven of those twelve phases were already audited**, in comparable or
greater depth, across five prior certification passes: `docs/production/`
(12 files), `docs/devops/` (12 files), `docs/operations/` (12 files),
`docs/appstore/` (10 files), `docs/testflight/` (10 files), plus the
executive `docs/final-certification/` (8 files). Re-deriving all of that from
a cold read would either contradict the earlier evidence-based findings for
no reason, or silently repeat them — neither is useful, and Release Freeze's
own standing instruction is "if it isn't necessary, don't change it," which
extends to not re-writing what's already correct.

**One phase had a genuine, verifiable gap: Google Play Console / Android
readiness.** Every existing App Store document is iOS-only — confirmed by
grep, not assumed. That gap is closed in `16-Play-Store-Readiness.md`.

This document is the index this phase adds: it maps your 12 requested
deliverables onto what already exists, states what changed since the last
certification pass (the CI fix, `114a1c4`), and gives the Top 10 action plan
you asked for at the end.

## Deliverable mapping

| # | Your requested deliverable | Where it lives | Status |
|---|---|---|---|
| 1 | Executive Summary | This document + `docs/final-certification/01-Executive-Summary.md` | ✅ |
| 2 | Infrastructure Architecture Diagram | `13-Architecture-Diagram.md` | ✅ **New this phase** |
| 3 | Environment Matrix | `14-Environment-Matrix.md` | ✅ **New this phase** |
| 4 | Configuration Matrix | `15-Configuration-Matrix.md` | ✅ **New this phase** |
| 5 | Secrets Matrix (names only) | `04-Secrets.md` | ✅ Already exists, still accurate |
| 6 | Deployment Checklist | `09-Launch-Checklist.md`, `docs/final-certification/03-Launch-Checklist.md` | ✅ Already exists |
| 7 | Rollback Plan | `08-Rollback.md` | ✅ Already exists |
| 8 | Disaster Recovery Checklist | `docs/operations/05-Disaster-Recovery.md`, `docs/devops/08-Disaster-Recovery.md` | ✅ Already exists |
| 9 | TestFlight Readiness Report | `docs/testflight/10-TestFlight-Certification.md`, `docs/appstore/02-TestFlight.md` | ✅ Already exists |
| 10 | Play Store Readiness Report | `16-Play-Store-Readiness.md` | ✅ **New this phase — genuinely absent before** |
| 11 | Production Readiness Score | `12-Production-Readiness.md`, `docs/final-certification/06-Executive-Scorecard.md` | ✅ Already exists |
| 12 | Remaining Launch Blockers | `docs/final-certification/04-Go-NoGo.md` (12 conditions) + item 5 below (new) | ✅ Already exists, +1 addition |

## What changed since the last certification pass

CI on this branch was red (`Typecheck & test` failing on a merge-only ESLint
conflict, `Dependency audit` showing a by-design-red check). Both are fixed
as of commit `114a1c4` — see `docs/release-freeze/CHANGELOG.md`, entry
"2026-07-25 — Fix red CI on PR #29." **Every "0 errors" verification cited in
this and prior phases is re-confirmed against the merged tree, not a branch
checkout** — that distinction is what caused the CI failure and is now
recorded explicitly in `docs/final-certification/07-Final-Certification.md`.

No other application code changed. This phase is documentation-only.

## Production Readiness Score (restated, not recomputed)

Per `docs/final-certification/README.md` and `06-Executive-Scorecard.md`:
**Overall Engineering 8.0/10 · Overall Launch Readiness 6.0/10 · Production
Readiness ~62%.** This phase found nothing that moves either number: the one
new finding (Play Store console tasks) is console configuration, the same
class of gap already reflected in the 6.0/10 launch-readiness figure via
Conditions 9–11 on the iOS side.

## Remaining Launch Blockers

The 12 conditions in `docs/final-certification/04-Go-NoGo.md` are unchanged
and remain the authority. This phase adds no new blocker — it adds
Android-side console tasks that run **parallel to**, not **in addition to**,
Conditions 9–11:

| Condition | iOS (existing) | Android (new, this phase) |
|---|---|---|
| Store record created | 10 — App Store Connect | `16-Play-Store-Readiness.md` §6 |
| Background-location justification | 11 — review notes | `16-Play-Store-Readiness.md` §3 (separate declaration form) |
| Privacy disclosure | Privacy Manifest (verified) | Data Safety form (facts already verified, form-filling only) |

## Risk classification (Phase 11 of your brief)

| ID | Finding | Class | Priority |
|---|---|---|---|
| R1 | No staging environment | Infrastructure | P0 — Condition 1 |
| R2 | `eas init` not run, OTA/rollback inert | Infrastructure | P0 — Condition 2 |
| R3 | No Sentry alerting wired to a human | Console configuration | P0 — Condition 3 |
| R4 | Backups/PITR unconfirmed, no restore rehearsed | Console configuration | P0 — Condition 4 |
| R5 | `journey_escalations` / `app_users` lack RLS | Code (one migration, already written) | P0 — Condition 5 |
| R6 | No Play Console record; Android Data Safety/background-location forms unfiled | App Store task (Android) | P1 — parallel to Conditions 9–11 |
| R7 | `google-services.json` absent, unenforced by `check-env.mjs` | Console + minor tooling gap | P2 |
| R8 | `READ_EXTERNAL_STORAGE`/`WRITE_EXTERNAL_STORAGE` unnecessary on modern Android | Technical debt | P3 |
| R9 | Build-number/versionCode collision risk without a committed increment | Operational task | P2 |
| R10 | Premium ship/no-ship decision outstanding | Product decision | P0 — Condition 12 |

No P0 in this list is new. R6–R9 are the net-new findings from this phase.

---

## Top 10 prioritized action plan — TestFlight to App Store submission

Ordered by impact and dependency. Items with no dependency on a prior item
can run in parallel; items that depend on an earlier one are marked.

| # | Task | Why it's here | Depends on |
|---|---|---|---|
| 1 | **`eas init`** | Restores OTA delivery *and* the fast-rollback path — the single highest value-per-effort action available, and the only cheap way this app can respond to a bad release short of a full store resubmission | — |
| 2 | **Create the staging Supabase project + Firebase project; deploy the backend off `*.replit.dev`** | Condition 1. Every SOS test currently writes to what would hold real emergencies — this blocks safe iteration on everything downstream | — |
| 3 | **Apply RLS to `journey_escalations` and `app_users`**; re-run `verify_backend_hardening.sql` | Condition 5, the only P0 that is pure code — the migration is already written, only untested against a live database | Ideally #2, so it's tested on staging first |
| 4 | **Confirm Supabase backups + PITR; rehearse one restore** | Condition 4 — RPO is currently unknown, meaning data loss may be unrecoverable | #2 |
| 5 | **Wire Sentry alert rules and fire each P1 rule as a test** | Condition 3 — 50 telemetry events currently emit into a void; the SRE Manager's recorded dissent is that alerting is a precondition for on-call, not an enhancement | Sentry DSN set (already templated) |
| 6 | **Create the App Store Connect record + fill `eas.json` `ascAppId`/`appleTeamId`; create the Google Play Console record** | Conditions 9–11 (iOS) and the new Android-parallel tasks in `16-Play-Store-Readiness.md` — both stores need a record before anything can submit | — |
| 7 | **Run one real EAS build; determine minimum iOS version; execute the Maestro `safe` suite once on the resulting build** | Condition 6 and the minimum-OS-version condition — this is the first point real device behaviour becomes observable rather than inferred from config | #1, #6 |
| 8 | **Trigger one real SOS to a tester-owned number; confirm SMS/WhatsApp delivery end-to-end** | Condition 7 — the one blocker whose failure would flip this certification to NO-GO outright | #7 |
| 9 | **15-minute smoke test + device matrix (iPhone SE + one current iPhone); sandbox purchase + Restore Purchases on device** | Conditions 8 and the RevenueCat device checks — the last "does it actually work on hardware" gate before external distribution | #7 |
| 10 | **VP Product's Premium ship/no-ship decision** | Condition 12 — the one item that is not infrastructure at all; if "no," the fix is removing the entry point, not shipping "coming soon" copy next to working purchase buttons (already fixed for the "yes" case in the App Store certification phase) | — (can run any time, but blocks final submission either way) |

**Sequencing note:** items 1–5 are pure infrastructure and have no
dependency on Apple or Google approval cycles — they can start immediately
and in parallel with each other. Items 6–9 gate on having a store record and
a real build, and are the actual TestFlight/Internal-track submission path.
Item 10 is a product decision, not an engineering task, and should not be
allowed to silently default to "yes" by inaction — the current code state
(Premium screen shows working purchase UI) already assumes "yes."

## Release Freeze classification

This entire phase is documentation. No `app.config.ts`, `eas.json`, or
application code changed. No CHANGELOG entry is required under the freeze's
own rule — that log records changes to shipped behavior, and none occurred
here.
