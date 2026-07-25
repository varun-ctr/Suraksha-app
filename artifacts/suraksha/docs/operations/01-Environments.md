# 1. Environment Separation & Migration Plan

> This phase overlaps Phase 10. `docs/devops/01-Environment.md` holds the full
> per-service audit and is not restated here. **What is new in this document is
> the migration plan** the audit called for but did not produce.

## Audit summary (unchanged from Phase 10)

Four environments were requested. **One exists.**

| Environment | Exists | Evidence |
|---|---|---|
| Development | ✅ | `.replit` `[userenv.shared]`; `eas.json` `development` profile |
| QA | ❌ | No profile, no env vars, no second project referenced anywhere |
| Staging | ❌ | Same |
| Production | ⚠️ Partial | `production` build profile + EAS channel; submit config still `TODO_*` |

Per-service verification, all from repository evidence:

| Service | Projects | Isolated? |
|---|---|---|
| Supabase | 1 (`bjeevqilbqxxtdhpvqlw`) | ❌ Shared |
| Firebase | Unknown — credentials are platform-side | ⚠️ **Requires platform access** |
| Backend | 1, on a `*.replit.dev` **dev** domain | ❌ Shared |
| RevenueCat | 3 app IDs (test / App Store / Play) | ✅ **Only isolated service** |
| Maps / Places | 1 key each | ❌ Shared |
| OpenAI | 1 key | ❌ Shared |
| Sentry | 1 DSN per surface, no environment tagging | ❌ Shared |
| Push (APNs/FCM) | Tied to the single Firebase project | ⚠️ Unknown |
| Apple credentials | EAS-managed | ⚠️ **Requires platform access** |
| Google credentials | `google-play-service-account.json`, not in repo (correct) | ⚠️ **Requires platform access** |

## Verdict: shared production resources are REJECTED

Per this phase's brief, shared production resources are rejected. They are
present. Concretely, today:

- Running the `emergency`-tagged Maestro flow, or any manual SOS test, writes to
  the same `sos_events` table that would hold real emergencies.
- A test that exhausts the OpenAI or Twilio quota exhausts it for real users.
- A destructive migration tested against "the database" is tested against the
  only one.

This invalidates an instruction given in two prior certifications
(`docs/qa-certification/`, `docs/testflight/`) that testers should "use a
staging backend." That backend does not exist. Recorded plainly because acting
on the old instruction would give false assurance.

---

## Migration plan

Four phases. Each is independently valuable and independently revertible —
stopping after Phase A still leaves things better than today.

### Phase A — Staging Supabase (highest value, lowest risk)

**Why first:** the database is where irreversible damage happens, and Supabase
projects are cheap to create and trivial to abandon.

1. Create a second Supabase project, `suraksha-staging`.
2. Apply migrations in order: `pnpm migrate` against `SUPABASE_DB_URL` pointed
   at staging. The 9 ordered migrations plus `schema_migrations` make this
   deterministic.
3. Enable **pg_cron** in the staging dashboard *before* running `003`, then
   verify the cleanup job exists — `003` silently skips scheduling if pg_cron is
   absent (`docs/devops/06-Monitoring.md`).
4. Run `migrations/tests/verify_backend_hardening.sql`. It asserts, among other
   things, that `anon` can neither read nor write `community_reports`. **This is
   the acceptance test for the whole phase** — if it passes on staging, the
   schema and its security posture are reproducible.
5. Seed a small synthetic dataset. Never copy production rows: they are real
   people's emergency contacts and location history.

**Rollback:** delete the project. Nothing else is touched.

### Phase B — Staging backend

1. Deploy a second `api-server` instance with staging env vars, pointing at the
   staging Supabase project.
2. Use **test credentials** for Twilio (magic numbers), Resend (sandbox sender),
   and RevenueCat (the `test_` key already exists).
3. Verify with the tooling added this phase:
   ```sh
   sh scripts/verify-deployment.sh https://staging-backend.example.com
   ```
   This is the gate. It fails if `firebase` or `supabase` is unconfigured —
   which matters because `/ready` itself returns HTTP 200 unconditionally
   (`02-Deployment.md`).

**Rollback:** tear down the deployment. Production is untouched throughout.

### Phase C — Wire the mobile app to staging

1. Add `env` blocks to `eas.json`:
   ```jsonc
   "preview":    { "env": { "EXPO_PUBLIC_BACKEND_URL": "https://staging-backend…", … } },
   "production": { "env": { "EXPO_PUBLIC_BACKEND_URL": "https://prod-backend…",   … } }
   ```
2. Point `development` at staging too — local development should never touch
   production.
3. Rebuild a `preview` build and confirm it reaches staging.
4. Update `.maestro/README.md`: the `emergency`-tagged flow's precondition
   ("staging backend only") becomes satisfiable for the first time.

**Rollback:** remove the `env` blocks; behaviour returns to inheriting the build
machine's environment.

**Note:** deliberately *not* done in Phase 10 or now, because adding `env`
blocks before a staging backend exists would point two profiles at the same
services and call it separation.

### Phase D — Separate remaining services (lower priority)

| Service | Action | Priority |
|---|---|---|
| Sentry | Use the `environment` tag (`staging`/`production`) — no second project needed | **High** — cheap, and stops staging noise polluting production alerting |
| Firebase | Second project for staging auth | Medium — highest effort; auth config is fiddly |
| Maps/Places | Separate keys with separate quotas + referrer restrictions | Medium — protects production quota from test burn |
| OpenAI | Separate key with its own spend cap | Medium — direct cost control |
| Apple/Google | No change; EAS handles credentials per-profile | — |

Sentry environment tagging is the best value-per-effort item in Phase D: it is a
one-line init change, needs no new project, and immediately makes production
alerting trustworthy.

### Sequencing and effort

A → B → C are strictly ordered. D is independent and can proceed in parallel.

| Phase | Type | Platform access needed |
|---|---|---|
| A | Infrastructure | Supabase |
| B | Infrastructure | Hosting + Supabase |
| C | Configuration (`eas.json` — code change, deferred to post-freeze) | Expo |
| D | Platform configuration | Sentry, Firebase, GCP, OpenAI |

## Release Freeze classification

No environment change was made this phase.

- **Rejected:** creating environments. Requires platform access this session
  does not have.
- **Rejected:** adding `eas.json` `env` blocks. Phase C is blocked on Phase B;
  doing it now would be theatre.
- **Accepted:** `scripts/verify-deployment.sh` — the acceptance gate Phase B
  needs. See `02-Deployment.md`.
