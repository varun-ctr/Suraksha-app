# 14. Environment Matrix

One row per service, one column per environment. This is the single fact
underlying Condition 1 in `docs/final-certification/04-Go-NoGo.md`, made
explicit rather than left implicit across five separate documents.

**Legend:** ✅ Exists, isolated · ⚠️ Exists, shared with another environment ·
❌ Does not exist · `[C]` requires console access to verify or create

| Service | Development | Staging | Production |
|---|---|---|---|
| **Firebase (Auth)** | ⚠️ One project, shared (`EXPO_PUBLIC_FIREBASE_*`) | ❌ Does not exist | ⚠️ Same project as Dev |
| **Supabase (Postgres + RLS + Storage)** | ⚠️ One project, shared | ❌ Does not exist | ⚠️ Same project as Dev |
| **Backend (`api-server`)** | ⚠️ Replit `*.replit.dev` dev domain | ❌ Does not exist | ⚠️ Same dev domain — **not moved to production infrastructure** |
| **Google Maps / Places** | ⚠️ One key, unrestricted-or-unknown restriction state `[C]` | ❌ N/A | ⚠️ Same key |
| **RevenueCat** | ✅ `EXPO_PUBLIC_REVENUECAT_TEST_API_KEY` (Test Store) — genuinely isolated | ❌ N/A | ⚠️ iOS/Android keys unverified as sandbox-vs-production `[C]` |
| **Sentry** | ✅ `environment` tag resolves to `"development"` under `__DEV__` — code-level isolation confirmed in `core/analytics/crashReporting.ts` | ❌ N/A | ⚠️ Same Sentry project, distinguished only by the `environment` tag, not a separate project `[C]` |
| **EAS (Build/Update)** | ✅ `development` profile, no channel — correctly isolated | ✅ `preview` profile/channel — correctly isolated | ❌ `easProjectId` unresolved — **the production channel does not functionally exist yet** |
| **App Store Connect / Play Console** | N/A | N/A | ❌ No record created either side — see `16-Play-Store-Readiness.md` |

## Reading this table

- **Every row that says "shared" means the same statement**: an SOS test
  triggered on a developer's device today writes to the same Postgres table,
  the same Firebase Auth tenant, and the same backend that a real emergency
  would use at launch. This is stated plainly, not to alarm — the SOS/journey
  code paths are unaffected by this and are the most carefully engineered part
  of the system (see `docs/final-certification/07-Final-Certification.md`) —
  but it is the single fact that makes "staging" Condition 1 non-negotiable.
- **RevenueCat and EAS's `development`/`preview` split are the only genuine
  environment isolation that exists today.** They are cited here as evidence
  isolation is achievable in this stack, not merely aspirational.
- **Sentry's environment tag is real isolation for *filtering*, not for
  *blast radius*.** A misconfigured alert rule in the one Sentry project
  affects both environments' visibility simultaneously.

## What creating staging actually requires (unchanged from `01-Environment-Setup.md`, restated as a checklist)

- [ ] `[C]` New Supabase project, same 9 migrations replayed
- [ ] `[C]` New Firebase project (or a second app within the existing one — a
      second **project** is safer for the reason above: Auth data isolation)
- [ ] `[C]` Backend deployed off `*.replit.dev`, pointed at the new Supabase
      project
- [ ] `eas.json` `preview`/`production` profiles gain `env` blocks pointing at
      the new project — **deliberately not done in this or any prior phase**
      because writing the blocks before the project exists would make the
      *absence* of isolation harder to notice, not easier (see `02-EAS.md`)
- [ ] `[C]` Second RevenueCat project or sandbox-only keys for staging builds

No code change accompanies this document. It restates verified facts already
present in `01-Environment-Setup.md`, `02-EAS.md`, and
`docs/operations/01-Environments.md` in one cross-service table, which none of
those three documents individually provided.
