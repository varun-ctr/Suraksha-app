# 11. Production Dry Run

A full rehearsal of deploy → verify → monitor → fail → roll back → recover,
executed **before** any real launch. Entirely new in this phase.

## Why rehearse

Every rollback and recovery procedure in this repository is **written but never
executed**. `docs/devops/08-Disaster-Recovery.md` records that no restore has
ever been attempted; `04-Rollback.md` records that OTA rollback is inert. A
procedure that has never been run is a hypothesis.

The dry run converts hypotheses into either verified capabilities or known gaps,
at a time when the cost of discovering a gap is an afternoon rather than an
outage during a real emergency.

## Prerequisites — the dry run cannot start without these

| # | Prerequisite | Why blocking |
|---|---|---|
| 1 | **Staging environment exists** (`01-Environments.md` Phases A–C) | Rehearsing against production defeats the purpose and risks real user data |
| 2 | **`eas init` complete** | Otherwise the OTA rollback rehearsal cannot run at all — the mechanism does not exist |
| 3 | Alert rules configured | Cannot rehearse detection without detection |
| 4 | On-call and escalation path named | Cannot rehearse escalation without people |
| 5 | At least two builds exist | Cannot rehearse "re-promote the prior build" with only one |

**Prerequisites 1 and 2 are not currently met.** The dry run is therefore
*designed* here but **not yet executable** — stated plainly rather than
presented as a completed exercise.

## Timeline — roughly one working day

### Stage 1 · Deploy (60 min)

- [ ] Deploy the backend to staging from a tagged commit
- [ ] `sh scripts/verify-deployment.sh https://staging-backend…` → **exit 0**
- [ ] Build `--profile preview` and install on ≥2 physical devices (include the
      smallest supported screen)
- [ ] Publish an OTA update to the staging channel; confirm it reaches devices

**Success:** clean deploy; verification passes; OTA lands.
**Record:** wall-clock time for each step. These become real deployment
estimates, replacing guesses.

### Stage 2 · Verify (45 min)

- [ ] `/healthz` 200; `/ready` shows all required integrations true
- [ ] Deliberately break it: unset `SUPABASE_SERVICE_ROLE_KEY`, redeploy,
      confirm `verify-deployment.sh` **fails with exit 1** and names supabase.
      *This proves the gate works rather than assuming it does.*
- [ ] Restore the key; confirm the script passes again
- [ ] 15-minute smoke test on device
- [ ] Maestro `safe` suite — **first execution ever**; expect selector fixes and
      budget time for them
- [ ] Sentry receiving events, confirmed **by release version tag**

**Success:** all checks pass; the failure injection was correctly caught.

### Stage 3 · Monitor (30 min)

- [ ] Generate representative traffic: sign-ins, journeys, an SOS
      (**staging + tester-owned numbers only**)
- [ ] Confirm each expected telemetry event appears in Sentry
- [ ] Trigger a **real** test alert and confirm it reaches the on-call phone.
      *Not a dashboard check — the actual page.*
- [ ] Capture baseline metrics

**Success:** every critical event observable; alerting demonstrably reaches a
human.

### Stage 4 · Rollback simulation (90 min)

Rehearse each layer that has a mechanism.

**4a — OTA rollback**
- [ ] Publish a deliberately broken JS bundle to staging
- [ ] Confirm devices pick it up and the defect is visible
- [ ] `eas update:rollback`
- [ ] Measure time-to-recovery on device → **this is your real OTA RTO**

**4b — Backend rollback**
- [ ] Deploy a broken backend commit
- [ ] Confirm alerts fire
- [ ] Redeploy the prior commit; run the verification script
- [ ] Measure time-to-recovery

**4c — Store rollback (procedural only)**
- [ ] Walk through halting a phased rollout in App Store Connect **without
      completing it**. Confirm the team knows where the control is and who has
      access. Access problems are best discovered now.

**Success:** each rollback works; measured RTOs recorded and compared against
the proposals in `docs/devops/08-Disaster-Recovery.md`.

### Stage 5 · Incident simulation (90 min)

Run as a real incident: declare severity, appoint a commander, keep the
timeline live.

**Scenario A — SOS dispatch failure (Sev 1)**
- [ ] Break Twilio config on staging
- [ ] Confirm `sos_alert_dispatch_failed` fires and pages
- [ ] Follow `docs/devops/07-Runbooks.md` §7.2
- [ ] **Confirm manual call/SMS/WhatsApp buttons still work** — the fallback
      users depend on
- [ ] Draft the user comms using the `09-Incident-Response.md` template
- [ ] Restore; verify

**Scenario B — Supabase outage / fail-open (Sev 2)**
- [ ] Point staging at an unreachable Supabase
- [ ] Confirm `rate_limit_fail_open` fires
- [ ] **Verify the app's local SOS still works** — trigger and cancel with the
      backend unreachable. This is the single most important assertion in the
      whole dry run.
- [ ] Confirm "Saving emergency record…" persists and resolves on restore
- [ ] Restore; confirm queued records reconcile without duplicates

**Scenario C — credential leak (Sev 1, tabletop)**
- [ ] Walk `07-Runbooks.md` §7.13 Class A without rotating anything real
- [ ] Confirm the team can locate every place the key is stored
- [ ] **Confirm the absence of audit logging is understood** — establishing what
      was accessed is currently not possible from application data

**Success:** correct severity; runbooks usable as written; the local SOS
guarantee holds under backend failure.

### Stage 6 · Recovery simulation (90 min)

- [ ] Run the restore drill from `05-Disaster-Recovery.md` into a scratch project
- [ ] Measure **real** RTO and RPO
- [ ] `migrations/tests/verify_backend_hardening.sql` must pass
- [ ] Confirm pg_cron needed manual enabling (expect yes — `003` skips silently)
- [ ] Point a scratch backend at the restored DB; verification script exits 0
- [ ] Delete the scratch project — it holds a copy of real data

**Success:** restore completes; harness passes; RTO/RPO measured rather than
proposed.

## Success criteria

The dry run **passes** only if all of:

- [ ] Deploy and verification clean, with times recorded
- [ ] Failure injection correctly caught by `verify-deployment.sh`
- [ ] Every critical telemetry event observable
- [ ] A real alert reached a real phone
- [ ] OTA rollback executed and measured
- [ ] Backend rollback executed and measured
- [ ] **Local SOS verified working with the backend fully unreachable**
- [ ] Restore completed; verification harness passed; RTO/RPO measured
- [ ] Every runbook used was accurate; corrections filed
- [ ] No step required knowledge that existed only in someone's head

**Any failure is a finding, not a reason to abandon the exercise.** Discovering
that PITR is not enabled, or that the on-call phone never rang, is the dry run
doing exactly its job.

## Output

1. Measured RTO/RPO replacing the proposals in
   `docs/devops/08-Disaster-Recovery.md`
2. Corrections to every runbook exercised
3. A verified alerting path
4. Maestro selector fixes from its first real execution
5. A go/no-go recommendation for public launch, backed by evidence rather than
   documentation

## Release Freeze classification

Design only. No code change.

**Blocked on:** staging (`01-Environments.md` Phases A–C) and `eas init`. Until
both exist, the dry run cannot be executed — which is itself the strongest
argument for prioritising them.
