# 4. Rollback Validation

> `docs/devops/07-Runbooks.md` §7.9 covers the emergency-rollback procedure.
> **New here:** the decision tree and the validation checklist.

## Rollback capability by layer — current reality

| Layer | Mechanism | Available today | Speed |
|---|---|---|---|
| **OTA (JS bundle)** | `eas update:rollback` | ❌ **No** — `easProjectId` is a placeholder, so the channel is inert | (minutes) |
| **Store (binary)** | Halt phased rollout / re-promote prior build | ⚠️ Halt yes; re-promote only if a prior build exists — **it does not, for a first release** | minutes / hours |
| **Backend** | Redeploy prior commit on Replit | ✅ Yes | ~15 min |
| **Database** | PITR / backup restore | ⚠️ **Unverified** — backup tier and PITR cannot be confirmed from the repo | hours |
| **Edge Function** | Redeploy prior version | ⚠️ Unknown — the `journey-deadline-check` function is not confirmed deployed at all | minutes |
| **Migration** | Reverse migration | ❌ **No down-migrations exist** | — |

### Migration rollback — the sharpest gap

All 9 migrations in `artifacts/api-server/migrations/` are forward-only. There
are no `down` scripts, and `scripts/migrate.ts` tracks applied migrations in
`schema_migrations` without any reverse path.

This is a defensible choice — down-migrations are frequently wrong and rarely
tested — but it means **the only rollback for a bad migration is a
point-in-time restore**, which is itself unverified. A destructive migration
against the single production database currently has no proven recovery path.

Mitigating factors, from actual migration content: several use the
`NOT VALID` → `VALIDATE CONSTRAINT` pattern, and `008` uses
`CREATE INDEX CONCURRENTLY` — both are low-lock, incremental, and comparatively
safe to apply. The risk is concentrated in future migrations, not the existing
set.

---

## Rollback decision tree

Start here when something is wrong in production.

```
Is the app crashing on launch?
├─ YES ──> SEVERITY 1. Local SOS is unreachable — the app's core purpose fails.
│           1. Halt the phased rollout immediately.
│           2. Re-promote a prior build if one exists.
│           3. If not: expedited-review roll-forward. State it is a safety app.
│           4. Notify users through any available channel.
│
└─ NO ───> Are emergency features (SOS trigger / countdown / cancel) affected?
    ├─ YES ──> SEVERITY 1. Same as above.
    │           Note: SOS activation is entirely local — if the app launches and
    │           SOS still fails, suspect a JS regression, not the backend.
    │
    └─ NO ───> Is it backend-only?
        ├─ YES ──> Redeploy the prior backend commit (~15 min).
        │           Then: sh scripts/verify-deployment.sh <url>
        │           No app rollback needed. Confirm SOS local path unaffected.
        │
        └─ NO ───> Is it a JS-only defect in the app?
            ├─ YES ──> OTA rollback would be correct… but is INERT today.
            │           Fall through to store rollback or roll-forward.
            │           (Fixing this is `eas init` — see below.)
            │
            └─ NO ───> Native defect.
                        Roll forward. There is no fast path.
                        Halt the rollout to limit blast radius.
```

### The branch that should worry you

Two of the four leaves end at "roll forward, there is no fast path," because OTA
is inert and no prior build exists. **For the first production release, the
rollback story is: halt the rollout and wait for Apple.**

`eas init` moves the JS-defect branch from hours-to-days down to minutes. It is
platform configuration, costs almost nothing, and is the highest
value-per-effort item across this phase and Phase 10 alike.

---

## Rollback checklist

Execute in order. Do not skip step 1 to investigate — halting is reversible,
exposure is not.

- [ ] **1. Halt the phased rollout** (App Store Connect / Play Console). Fastest
      lever that actually works today.
- [ ] **2. Declare severity** using `09-Incident-Response.md`. Start the incident
      timeline now, not afterwards.
- [ ] **3. Identify the deployed artifact.** Which commit? Which build number?
      **No git tags exist**, so this currently means correlating build numbers
      with commit history by hand.
- [ ] **4. Choose the layer** using the decision tree above.
- [ ] **5. Execute:**
  - Backend → redeploy prior commit → `sh scripts/verify-deployment.sh <url>`
  - Store → re-promote prior build, or begin expedited-review roll-forward
  - OTA → **unavailable**; do not plan around it
  - Database → PITR restore (see `05-Disaster-Recovery.md`) — last resort
- [ ] **6. Verify** with the validation checklist below.
- [ ] **7. Communicate.** For a safety app, say explicitly whether emergency
      features were affected — users make real decisions on that basis.
- [ ] **8. Postmortem** within 48 hours (`09-Incident-Response.md`).

---

## Rollback validation checklist

A rollback is not complete when the old version is live. It is complete when the
old version is *verified working*.

### Backend rollback

- [ ] `sh scripts/verify-deployment.sh <url>` exits 0
- [ ] `/healthz` returns 200
- [ ] `/ready` shows `firebase: true`, `supabase: true`
- [ ] Backend 5xx rate returned to baseline
- [ ] **No `rate_limit_fail_open` alerts** — confirms the service-role key is
      present in the rolled-back config. A rollback that drops this env var
      silently disables all abuse protection.
- [ ] A test SOS write reaches `sos_events` (staging, or a controlled
      production test with a tester-owned contact)

### App rollback

- [ ] Prior build installs and launches on a physical device
- [ ] `docs/testflight/04-Smoke-Test.md` passes (15 min)
- [ ] **SOS: trigger → cancel during countdown → returns to idle.** Non-negotiable.
- [ ] Journey start → check-in
- [ ] Sign-in works
- [ ] Sentry receiving events from the rolled-back version — confirm by version
      tag, not by assuming
- [ ] Crash-free sessions recovering

### Database rollback

- [ ] `schema_migrations` matches the expected head
- [ ] `migrations/tests/verify_backend_hardening.sql` passes — this is the
      security-posture check, and a restore that comes back with wrong RLS is
      worse than one that fails loudly
- [ ] pg_cron cleanup job exists and is scheduled (silently skipped by `003` if
      the extension is absent)
- [ ] Row counts plausible against pre-incident figures
- [ ] Spot-check that a known user's emergency contacts are intact

### Always

- [ ] Incident timeline updated with what was rolled back and when
- [ ] Root cause identified, or explicitly recorded as still unknown
- [ ] A regression test added if the cause was code-level
- [ ] Known-issues list updated

## Release Freeze classification

No rollback mechanism was changed. All findings are platform or process work.

**Deferred to platform, in priority order:** `eas init` (restores the fast path);
confirm Supabase PITR; rehearse a restore (`05-Disaster-Recovery.md`); adopt
release tagging so step 3 stops being manual archaeology.
