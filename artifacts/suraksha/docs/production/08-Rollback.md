# 8. Rollback Guide

> Decision tree and validation checklist are in
> `docs/operations/04-Rollback.md`. This document is the operator-facing
> procedure.

## Capability today — read this before planning around it

| Layer | Mechanism | Available | Speed |
|---|---|---|---|
| OTA (JS) | `eas update:rollback` | ❌ **No** — `easProjectId` placeholder | (minutes) |
| Store | Halt phased rollout | ✅ Yes | minutes |
| Store | Re-promote prior build | ⚠️ Only if one exists — **not for a first release** | hours |
| Backend | Redeploy prior commit | ✅ Yes | ~15 min |
| Database | PITR restore | ⚠️ **Unverified** | hours |
| Migration | Reverse migration | ❌ **None exist** | — |

**For the first production release there is no fast rollback path.** Halting the
phased rollout and rolling forward is the entire strategy. Say this out loud
during release approval rather than discovering it mid-incident.

`eas init` moves the JS-defect case from hours-to-days to minutes. It is one
command and remains the highest value-per-effort item in this project.

## Emergency rollback procedure

**Step 1 is not "investigate."** Halting is reversible; exposure is not.

1. **Halt the phased rollout.** App Store Connect → Phased Release → Pause.
   Play Console → halt the staged rollout.
2. **Declare severity** (`11-Incident-Response.md`). Start the timeline now.
3. **Answer the first question: can users still trigger and cancel an SOS?**
   SOS activation, countdown, and cancel are entirely local — if the app
   launches, they work. This determines severity and what you tell users.
4. **Identify the deployed artifact.** Which commit, which build number.
   **No git tags exist**, so this currently means correlating build numbers with
   commit history by hand — start tagging (`03-CI-CD.md`).
5. **Choose the layer** (decision tree in `docs/operations/04-Rollback.md`).
6. **Execute:**
   - Backend → redeploy prior commit → `sh scripts/verify-deployment.sh <url>`
   - Store → re-promote prior build, or begin expedited-review roll-forward
   - OTA → **unavailable**; do not plan around it
   - Database → PITR (`07-Backups.md`) — last resort
7. **Validate** (checklist below).
8. **Communicate.** State explicitly whether emergency features were affected.
9. **Postmortem** within 48 hours.

## Validation after rollback

A rollback is complete when the old version is *verified working*, not when it
is live.

**Backend**
- [ ] `sh scripts/verify-deployment.sh <url>` exits 0
- [ ] `/ready` shows `firebase: true`, `supabase: true`
- [ ] 5xx rate back to baseline
- [ ] **No `rate_limit_fail_open`** — confirms the rolled-back config still
      carries the service-role key. A rollback that drops that env var silently
      disables all abuse protection and SOS deduplication.

**App**
- [ ] Prior build installs and launches on a physical device
- [ ] 15-minute smoke test passes
- [ ] **SOS: trigger → cancel during countdown → returns to idle.** Non-negotiable.
- [ ] Journey start → check-in
- [ ] Sign-in works
- [ ] Sentry receiving events **tagged with the rolled-back release** — now
      verifiable, since release tagging ships (`05-Monitoring.md`)

**Database**
- [ ] `schema_migrations` at the expected head
- [ ] `verify_backend_hardening.sql` passes
- [ ] pg_cron cleanup job exists
- [ ] Row counts plausible; spot-check a known user's contacts

## OTA rollback (once `eas init` is done)

```sh
eas update:list --branch production          # find the last good update
eas update:rollback --branch production      # roll back
# or republish a known-good commit:
eas update --branch production --message "rollback to <sha>"
```

**The version trap.** Runtime version is the marketing version
(`policy: "appVersion"`). An OTA update only reaches binaries whose `version`
matches. If a hotfix bumped `version`, publishing an OTA on the new version does
**not** reach users still on the old binary. For a JS-only fix intended for
existing users, do not bump `version` (`02-EAS.md`).

## Hotfix procedure

1. Branch from the released tag — or from the release commit if untagged.
2. **Smallest possible change.** Resist bundling anything else.
3. Full regression gate: tsc, lint, madge, tests, web export.
4. `node scripts/check-env.mjs production`
5. Smoke test on a physical device.
6. **Decide OTA vs. binary, and get the version right** (above).
7. Log it in `docs/release-freeze/CHANGELOG.md` with its Launch Blocker
   justification.
8. Phased rollout; monitor per `09-Launch-Checklist.md`.

## Backend rollback

```sh
git log --oneline -10          # identify the last good commit
# redeploy that commit via the Replit deployment UI
sh scripts/verify-deployment.sh https://<backend-url>
```

Confirm the redeployed instance still has every env var — the verification
script's required-integration check exists precisely for this case.

## Migration rollback — there isn't one

All 9 migrations are forward-only. No `down` scripts exist and `migrate.ts`
tracks applied migrations without a reverse path.

This is a defensible choice: untested down-migrations are frequently wrong. But
it means **the only rollback for a bad migration is a point-in-time restore**,
which is itself unverified (`07-Backups.md`).

Mitigating: several migrations use `NOT VALID` → `VALIDATE CONSTRAINT`, and
`008` uses `CREATE INDEX CONCURRENTLY` — low-lock, incremental, comparatively
safe. The risk sits in *future* migrations, not the existing set.

**Before any new migration:** rehearse it on a scratch restore first, and
confirm PITR is enabled and its retention window covers your rollback horizon.

## Release Freeze classification

No rollback mechanism changed. All findings are platform or process work.

**Deferred to platform, priority order:** `eas init` (restores the fast path);
confirm PITR; rehearse a restore; adopt release tagging so step 4 stops being
manual archaeology.
