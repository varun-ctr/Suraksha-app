# 5. Backup & Disaster Recovery

> Backup/PITR status and RTO/RPO proposals are in
> `docs/devops/08-Disaster-Recovery.md`. **New here:** the recovery playbook and
> a concrete restore-drill procedure.

## Verification status — nothing upgraded without evidence

| Item | Status |
|---|---|
| Migrations reproduce the schema deterministically | ✅ **Verified** — 9 ordered files + `schema_migrations` |
| Security posture verifiable after restore | ✅ **Verified** — `migrations/tests/verify_backend_hardening.sql` exists and asserts RLS behaviour including anon denial |
| Supabase automated backups | ⚠️ **Requires platform access** — plan-tier dependent |
| PITR enabled + retention window | ⚠️ **Requires platform access** — paid add-on on most tiers; must not be assumed |
| Backup retention period | ⚠️ **Requires platform access** |
| Restore ever tested | ❌ **No** — no evidence anywhere in the repo |
| Database export procedure | ❌ Not documented (until now — see below) |
| Storage backup | ✅ **N/A, verified** — Supabase Storage buckets are commented out in `DATABASE_SETUP.sql`; contact avatars use a bucket configured platform-side. **Requires platform access** to confirm whether that bucket is backed up. |
| Secrets backup | ❌ **Unknown / likely unrecoverable** — no vault evidence; losing the Replit account means re-issuing every credential |
| Firebase Auth user export | ❌ Not scheduled |

**The core asymmetry, restated because it governs everything below:** the schema
is fully reproducible from source; **the data is not.** Migrations rebuild an
empty database. Every user's emergency contacts, SOS history, and journey
records depend entirely on Supabase-side backups this repository cannot confirm
exist.

## RTO / RPO

No RTO or RPO is defined anywhere in this repository. Proposed targets are in
`docs/devops/08-Disaster-Recovery.md` and are explicitly *proposals*, not
measurements. The two that should concern an operator:

- **Bad mobile release:** proposed 1h RTO is **currently unachievable** — OTA is
  inert and no prior build exists. Realistically hours to days.
- **Data loss:** RPO is **unknown**, resting on PITR that may not be enabled and
  a restore never rehearsed.

---

## Recovery playbook

### Scenario A — Bad migration or data corruption

**Detection:** application errors after a migration; wrong row counts; RLS
behaving unexpectedly.

1. **Stop writes if possible.** Take the backend offline only after weighing the
   cost: doing so also stops automatic SOS SMS dispatch. Client-side SOS
   (trigger, countdown, cancel) and journey timing continue regardless — they are
   local. For a safety app, degraded-but-up usually beats down.
2. **Establish the target timestamp** — the last known-good moment, before the
   migration or corruption.
3. **Restore.** Prefer PITR to that timestamp. If PITR is unavailable, restore
   the most recent backup and accept the data gap.
4. **Verify** using the drill checklist below — in particular
   `verify_backend_hardening.sql`. A restore that returns with wrong RLS is
   worse than a failed restore, because it looks fine.
5. **Re-check pg_cron.** `003_cleanup_jobs.sql` wraps its `cron.schedule` in an
   exception handler that silently skips if the extension is unavailable. A
   restored project without pg_cron enabled runs migrations "successfully" with
   **no cleanup job**, and the write-hot `rate_limit_counters` and
   `sos_idempotency_cache` then grow unbounded.
6. **Reconnect** the backend; run `sh scripts/verify-deployment.sh <url>`.
7. **Reconcile.** SOS offline queue and idempotency keys mean clients re-send
   pending emergency records on reconnect — some of the gap self-heals.

### Scenario B — Total Supabase project loss

1. Create a new project.
2. **Enable pg_cron first**, then `pnpm migrate`.
3. Restore data from the most recent backup, if one exists. If not, this is
   unrecoverable data loss — state that plainly rather than implying otherwise.
4. Run `verify_backend_hardening.sql`.
5. Update `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` in platform secrets and
   in the mobile build config; rebuild and release the app if the URL changed.
6. Schedule the `journey-deadline-check` Edge Function — nothing in the repo
   does this automatically.

### Scenario C — Platform account loss (Replit / Supabase / Expo)

Currently the **worst** scenario, because secrets exist only in the platform:
every credential would need re-issuing from its provider, and there is no
inventory of *values* (only of names, in `.env.example`).

Mitigation is cheap and not yet done: copy every secret into a team password
manager. This is the single highest-value item in this document that costs
nothing but discipline.

---

## Restore drill procedure

Run **quarterly**, and once before public launch. Roughly 2 hours. Never against
production.

### Preparation
- [ ] Scratch Supabase project (`suraksha-restore-drill`)
- [ ] Note the current production `schema_migrations` head
- [ ] Record the start time — the drill measures RTO, so timing is the point

### Execute
- [ ] **1.** Trigger a restore from the most recent production backup into the
      scratch project. *If this step is impossible, the drill has already found
      the most important thing it could find — stop and fix backups.*
- [ ] **2.** Record elapsed time to first-available database. **This is your
      real RTO for the database layer**, replacing the current proposal.
- [ ] **3.** Record the backup's timestamp vs. the restore point. **This is your
      real RPO.**
- [ ] **4.** Enable pg_cron; confirm `cron.job` contains the cleanup entry.
- [ ] **5.** Run `pnpm migrate` — should be a no-op if the backup was current.
- [ ] **6.** Run `migrations/tests/verify_backend_hardening.sql`. **Must pass.**
- [ ] **7.** Point a scratch backend at it; run
      `sh scripts/verify-deployment.sh <scratch-url>` — must exit 0.
- [ ] **8.** Spot-check integrity: pick a known test user, confirm their
      emergency contacts and a journey record survived intact.
- [ ] **9.** Confirm RLS from the client side: with an anon key, attempt to read
      `community_reports` and another user's `sos_events`. Both must fail.

### Record
- [ ] Measured RTO and RPO, written down and compared against the proposed
      targets — update the targets to reality rather than aspiration
- [ ] Anything that did not work
- [ ] Whether `verify_backend_hardening.sql` passed
- [ ] Whether pg_cron needed manual enabling (expect yes)

### Teardown
- [ ] Delete the scratch project — it holds a copy of real user data and must
      not outlive the drill
- [ ] File follow-ups for anything that failed

**Drill success criteria:** a restore completes; the verification harness passes;
measured RTO/RPO are recorded; and the team knows the procedure works rather
than believing it does. An untested backup is a hypothesis, not a control.

## Release Freeze classification

No disaster-recovery change was made — nothing here is implementable without
platform access.

**Platform tasks, priority order:** confirm the backup tier and enable PITR;
run the drill above; copy secrets into a vault; schedule a Firebase Auth export;
confirm the avatar storage bucket is backed up.
