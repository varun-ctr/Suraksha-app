# 8. Release Process

> Pre-release gates and first-hour/day/week monitoring are in
> `docs/devops/09-Release-Operations.md`. **New here:** the release calendar and
> the two approval checklists.

## Release calendar

A cadence proposal, not a mandate — the point is predictability, so that
"release day" is never also "first time we tried this."

| Type | Cadence | Window | Approval |
|---|---|---|---|
| **Backend** | As needed | Tue–Thu, 10:00–15:00 local | Engineering lead |
| **Mobile — patch** | Every 2 weeks if warranted | Tue–Wed | Release approval checklist |
| **Mobile — minor** | Monthly | Tue–Wed | Release approval checklist |
| **Hotfix** | On demand | Any time | Rollback/hotfix approval |
| **Migration** | Bundled with backend | Tue–Wed, off-peak | Engineering lead + DBA |

**Never release on a Friday, or the day before a holiday.** Standard practice,
and it matters more here than usual: rollback is currently slow
(`04-Rollback.md`), so an unattended weekend of exposure is a real cost rather
than a theoretical one.

**Do not batch a migration with a mobile release.** If both ship together and
something breaks, you cannot tell which caused it, and the two have completely
different rollback paths — one is a redeploy, the other is an unverified PITR
restore.

## Release approval checklist

Sign-off required before a build is submitted. All boxes, or no release.

**Engineering**
- [ ] `docs/testflight/09-Regression-Gate.md` fully passed (tsc, lint, madge,
      tests, web export)
- [ ] CI green on the exact release commit
- [ ] No `TODO_*` placeholder in `eas.json` or `app.config.ts`
- [ ] `EXPO_PUBLIC_SENTRY_DSN` present — **without it the release is entirely
      unmonitored and nothing warns**
- [ ] Backend deployed and `sh scripts/verify-deployment.sh <url>` exits 0
- [ ] Version and build number correct; **OTA implication understood** (bumping
      `version` orphans OTA for existing installs — `docs/devops/05-Versioning.md`)
- [ ] Release commit tagged (no tags exist today — start with this release)

**QA**
- [ ] 15-minute smoke test on a physical device
- [ ] Device matrix on at least the minimum pool
- [ ] Maestro `safe` suite — passed, **or explicitly recorded as not yet
      executed**. Do not tick this because the files exist.
- [ ] Known-issues list current

**Operations**
- [ ] Rollback path confirmed **and named out loud**. If OTA is still inert, the
      answer is "halt the rollout and roll forward" — say so before shipping,
      not during an incident.
- [ ] On-call responder identified and available for the first hour
- [ ] Alert rules live and tested (`06-Monitoring.md`)
- [ ] Phased rollout percentage agreed

**Product**
- [ ] Release notes written, accurate, and specific about emergency-feature
      changes
- [ ] App Store metadata current
- [ ] Any "coming soon" copy verified against what actually ships

**Sign-off**
```
Release: ______  Commit: ______  Build: ______  Date: ______
Engineering: ______  QA: ______  Operations: ______  Product: ______
Rollback path for this release: ________________________________
```

## Rollback approval checklist

Deliberately lighter than release approval. **Rolling back must be easier than
shipping**, or people hesitate when hesitation is the expensive choice.

**Any one of these authorises an immediate halt without further approval:**
- [ ] Crash on launch on any supported device
- [ ] SOS cannot be triggered or cancelled
- [ ] Any `sos_alert_dispatch_failed`
- [ ] Authentication broken for a reproducible cohort
- [ ] Confirmed data loss
- [ ] Confirmed security exposure

Halting a phased rollout is reversible; exposure is not. **Halt first, discuss
after.**

**Full rollback (beyond halting) requires:**
- [ ] Incident severity declared (`09-Incident-Response.md`)
- [ ] Rollback layer chosen via the decision tree (`04-Rollback.md`)
- [ ] Engineering lead approval — *or*, if unreachable within 15 minutes, on-call
      proceeds and documents the decision
- [ ] Validation checklist ready to run afterwards

**Rollback sign-off**
```
Incident: ______  Severity: ______  Decided by: ______  Time: ______
Layer(s) rolled back: ______  Validation passed: [ ] Yes [ ] No
```

## Launch-day checklist

**T-24h**
- [ ] Release approval complete and signed
- [ ] Backend stable for ≥24h; verification script green
- [ ] On-call confirmed; escalation path tested (page yourself once)
- [ ] Rollback path confirmed and named

**T-1h**
- [ ] Alerting confirmed live — trigger a test alert rather than assuming
- [ ] Sentry receiving events from the release build, confirmed **by version
      tag**
- [ ] Baseline metrics captured for comparison
- [ ] Team available

**T-0**
- [ ] Start phased rollout — **not 100%**. With rollback slow, the rollout
      percentage *is* the blast-radius control.
- [ ] Confirm the build is live in the store
- [ ] Install from the store on a clean device; run the smoke test against the
      real released artifact, not a preview build
- [ ] Start the incident timeline document pre-emptively — it costs nothing and
      means the clock starts correctly if something happens

**T+1h onward:** `docs/devops/09-Release-Operations.md` first-hour / first-day /
first-week checklists, including the abort criteria.

## Release Freeze classification

No release-process change was made — this is process documentation.

**Rejected:** creating a release workflow (needs credentials that do not exist);
back-dating tags (they would be fiction). **Deferred to platform:** branch
protection, GitHub environment approval gates.
