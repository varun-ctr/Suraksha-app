# 7. Backups & Disaster Recovery

Every item is **Verified**, **Platform Required**, or **Not Configured**.
Nothing is marked verified without repository evidence.

## Status

| Item | Status |
|---|---|
| Schema reproducible from source | ✅ **Verified** — 9 ordered migrations + `schema_migrations` |
| Post-restore security verification | ✅ **Verified** — `migrations/tests/verify_backend_hardening.sql` asserts RLS incl. anon denial |
| Deployment verification tooling | ✅ **Verified** — `scripts/verify-deployment.sh`, tested |
| Supabase automated backups | ⚠️ **Platform Required** — tier-dependent |
| PITR enabled + retention | ⚠️ **Platform Required** — paid add-on on most tiers; must not be assumed |
| Backup retention period | ⚠️ **Platform Required** |
| Restore ever tested | ❌ **Not Configured** — no evidence anywhere |
| Database export procedure | ✅ Documented below (previously undocumented) |
| Storage backup | ⚠️ **Platform Required** — Storage buckets are commented out in `DATABASE_SETUP.sql`; the contact-avatar bucket is platform-side |
| Secrets backup | ❌ **Not Configured** — likely unrecoverable if the account is lost |
| Firebase Auth export | ❌ **Not Configured** |
| Down-migrations | ❌ **Not Configured** — all 9 are forward-only |

**The asymmetry that governs everything here:** schema is fully reproducible;
**data is not.** Migrations rebuild an empty database. Every user's emergency
contacts, SOS history, and journey records depend entirely on Supabase-side
backups this repository cannot confirm exist.

## Backup checklist (platform)

- [ ] Confirm the Supabase plan tier and what backups it includes
- [ ] Confirm backup frequency and retention window
- [ ] **Enable PITR** — without it, RPO is the age of the last daily backup
- [ ] Confirm the contact-avatars Storage bucket is included
- [ ] Schedule a Firebase Auth export (`firebase auth:export`)
- [ ] Copy every secret into a team password manager
- [ ] Record where backups live and who can restore them

## PITR checklist (platform)

- [ ] PITR enabled on the production project
- [ ] Retention window recorded (this **is** your RPO ceiling)
- [ ] Someone other than the person who enabled it can find the restore control
- [ ] Cost understood — PITR is billed separately on most tiers

## Restore checklist

Ordering matters; step 2 is the one most likely to be skipped and most likely
to cause a silent problem later.

- [ ] **1.** Identify the target timestamp (last known-good moment)
- [ ] **2.** **Enable `pg_cron` on the target project BEFORE running migrations.**
      `003_cleanup_jobs.sql` wraps `cron.schedule` in an exception handler that
      *silently skips* if the extension is absent. Migrations then report
      success with no cleanup job, and `rate_limit_counters` /
      `sos_idempotency_cache` grow unbounded.
- [ ] **3.** Restore from PITR or the most recent backup
- [ ] **4.** Verify `schema_migrations` matches the expected head; run
      `pnpm migrate` for any gap
- [ ] **5.** Run `migrations/tests/verify_backend_hardening.sql` — **must pass.**
      A restore that returns with wrong RLS is worse than one that fails
      loudly, because it looks fine.
- [ ] **6.** `SELECT * FROM cron.job;` — confirm the cleanup entry exists
- [ ] **7.** Re-schedule the `journey-deadline-check` Edge Function
- [ ] **8.** Update `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` if the project
      changed; redeploy the backend
- [ ] **9.** `sh scripts/verify-deployment.sh <backend-url>` → must exit 0
- [ ] **10.** Spot-check a known test user's emergency contacts and one journey
- [ ] **11.** Confirm RLS from the client side: with an anon key, attempt to read
      `community_reports` and another user's `sos_events` — both must fail

## Database export

```sh
# Full logical dump (requires SUPABASE_DB_URL)
pg_dump "$SUPABASE_DB_URL" --no-owner --no-acl -F c -f suraksha-$(date +%F).dump

# Schema only — useful for diffing against the migration set
pg_dump "$SUPABASE_DB_URL" --schema-only --no-owner -f schema-$(date +%F).sql

# Restore into a scratch project
pg_restore -d "$TARGET_DB_URL" --no-owner --no-acl suraksha-YYYY-MM-DD.dump
```

**A dump contains real emergency contacts and location history.** Treat the file
as production data: encrypt at rest, never commit it, never leave it on a laptop,
delete it when done.

## Recovery drill

Run **quarterly** and once before public launch. ~2 hours. Never against
production.

### Preparation
- [ ] Scratch Supabase project (`suraksha-restore-drill`)
- [ ] Note the current production `schema_migrations` head
- [ ] **Record the start time** — the drill measures RTO, so timing is the point

### Execute
- [ ] Trigger a restore from the most recent production backup into the scratch
      project. *If this is impossible, the drill has already found the most
      important thing it could find — stop and fix backups.*
- [ ] **Record elapsed time to first-available database → your real database RTO**
- [ ] **Record backup timestamp vs. restore point → your real RPO**
- [ ] Work through the restore checklist above, steps 2–11
- [ ] Note anything that required knowledge not written down

### Record
- [ ] Measured RTO and RPO — **update the proposed targets to reality rather
      than aspiration**
- [ ] Whether `verify_backend_hardening.sql` passed
- [ ] Whether pg_cron needed manual enabling (expect yes)
- [ ] Everything that did not work

### Teardown
- [ ] **Delete the scratch project** — it holds a copy of real user data and must
      not outlive the drill

**Success criteria:** the restore completes; the verification harness passes;
RTO/RPO are measured; and the team knows the procedure works rather than
believing it does. An untested backup is a hypothesis, not a control.

## RTO / RPO

**No RTO or RPO is defined anywhere in this repository.** Stating measured
numbers would be fabrication. Proposals are in
`docs/devops/08-Disaster-Recovery.md`; the drill above replaces them with
measurements.

Two proposals that are currently **unachievable**, stated plainly:

- **Bad mobile release, proposed 1h RTO.** OTA is inert and no prior build
  exists to re-promote. Realistically hours to days. Fixed by `eas init`.
- **Data loss RPO.** Unknown — rests on PITR that may not be enabled and a
  restore never rehearsed.

## Disaster recovery scenarios

Full playbooks in `docs/operations/05-Disaster-Recovery.md` (bad migration,
total project loss, platform account loss). The scenario worth repeating here:

**Platform account loss is currently the worst case**, because secrets exist
only in the platform. Every credential would need re-issuing, and nothing
records what the values were. `.env.example` documents names, not values.
Mitigation costs minutes: copy secrets into a vault.

## Release Freeze classification

No backup configuration was changed — all requires platform access.

**Implemented:** the restore checklist now explicitly orders pg_cron before
migrations, and step 9 uses `scripts/verify-deployment.sh` — a gate that did not
exist before this session.
