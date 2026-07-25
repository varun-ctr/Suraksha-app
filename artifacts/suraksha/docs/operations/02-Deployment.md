# 2. Deployment Pipeline & Production Readiness Validation

> CI/CD internals are covered in `docs/devops/03-CI-CD.md` and EAS profiles in
> `docs/devops/04-EAS.md`. **New here:** branch strategy, release tagging, build
> promotion, and the health/readiness validation this phase's Section 8 asks for.

## Current pipeline

| Stage | Exists | Evidence |
|---|---|---|
| GitHub Actions CI | ✅ | `.github/workflows/ci.yml` — typecheck, test, lint, circular deps, web export, report-only audit |
| EAS Build | ⚠️ Configured, unexercised | 3 profiles in `eas.json`; no evidence of a completed build |
| EAS Submit | ❌ Blocked | `ascAppId` / `appleTeamId` are `TODO_*` |
| OTA Updates | ❌ **Inert** | `easProjectId` placeholder → `updates.url` points at a non-existent project |
| Branch strategy | ⚠️ Informal | `main` + feature branches; PR merges observed (`Merge pull request #16`) |
| Release tagging | ❌ **None** | `git tag -l` → **0 tags** |
| Build promotion | ❌ None | No mechanism promotes a verified build between environments |

## Dev → Staging → Production: does it hold?

**No.** There is one environment (`01-Environments.md`), so there is no promotion
path to enforce. The requested `Development → Staging → Production` flow cannot
exist until that migration plan's Phases A–C complete.

## "No direct deployment to production" — currently unenforceable

Nothing prevents it. There is no branch protection evidence in the repository
(it is a GitHub setting, not a file — **requires platform access to verify**),
no environment gate, and no approval step. The backend deploys from Replit,
which is a manual action against the only environment that exists.

**Recommended enforcement**, all platform configuration:

1. Branch protection on `main`: require the CI workflow to pass, require one
   approving review, disallow force-push.
2. A GitHub **Environment** named `production` with a required reviewer, so any
   future release workflow blocks on human approval.
3. Deploy production only from a tagged commit (see below).

None of these is a code change; all need repository/organisation settings.

## Release tagging — absent, and worth fixing

Zero tags exist. This has a concrete operational cost: `docs/devops/07-Runbooks.md`
§7.10 says "branch from the released tag," and there is no tag to branch from.
Incident response currently starts by guessing which commit shipped.

**Proposed convention** (operational process, no code change):

```
v1.0.0            marketing release, matches app.config.ts `version`
v1.0.0+build.12   optional, if a build number needs disambiguating
backend-2026.07.24 backend deploys, which version independently of the app
```

Tag at the exact commit a build was produced from, immediately after the build
succeeds — not before, so a failed build leaves no misleading tag.

## Build promotion

The correct model for this stack, once staging exists:

1. CI green on the commit.
2. `eas build --profile preview` → install on devices → run the Maestro `safe`
   suite and the 15-minute smoke test.
3. **Promote the same commit**, not a rebuild, to `--profile production`.
4. Tag.
5. Phased store rollout.

Step 3 matters: rebuilding from the same commit can still differ if a floating
dependency resolves differently. `pnpm-lock.yaml` is committed and CI uses
`--frozen-lockfile`, which makes this low-risk — worth stating as the reason
rather than leaving it to chance.

---

## Production readiness validation (Section 8)

### Health and readiness endpoints — audited

`artifacts/api-server/src/routes/health.ts`:

| Endpoint | Behaviour |
|---|---|
| `GET /healthz`, `/health`, `/api` | Returns `{status:"ok"}`, schema-validated via `HealthCheckResponse.parse` |
| `GET /ready` | Returns `{status:"ok", integrations:{firebase, supabase, twilio, openai, resend, googlePlaces}}` — env-presence only, no outbound calls |

**Good design, deliberately:** `/ready` makes no network calls, so it cannot
hang or flap on a downstream blip, and it never leaks secret values — only
booleans.

### Finding: `/ready` always returns HTTP 200 — P1

`/ready` returns status 200 **unconditionally**, even when `firebase` and
`supabase` are both `false`. Any probe that checks only the status code will
route traffic to a completely mis-provisioned instance.

This matters more than it looks, because of what a missing Supabase key does:
rate limiting and SOS idempotency **both fail open silently**
(`docs/devops/10-Infrastructure-Security.md`). A mis-provisioned instance is not
merely degraded — it has no abuse protection and can send duplicate emergency
SMS.

**Deliberately NOT fixed in code.** Changing `/ready` to return 503 on missing
required integrations is a two-line change and is tempting. It was rejected
because **an autoscaler or platform health check may already depend on `/ready`
returning 200**. Flipping it to 503 blind could take the service out of rotation
and cause the outage it was meant to prevent. Whether anything consumes `/ready`
today requires platform access to determine.

**Fixed operationally instead** — see below.

### Deployment verification tooling — added this phase

`scripts/verify-deployment.sh` closes the gap operator-side without touching the
endpoint:

```sh
sh scripts/verify-deployment.sh https://backend.example.com
sh scripts/verify-deployment.sh https://backend.example.com --allow-degraded
```

- Checks `/healthz` returns 200.
- Reads `/ready`'s integrations map and classifies each as required or optional.
- **Fails (exit 1)** if `firebase` or `supabase` is missing — with an explicit
  note about the fail-open consequence.
- Fails on missing optional integrations too, unless `--allow-degraded` is
  passed, so a degraded deploy is always a deliberate decision.
- Surfaces integrations the script does not yet classify, so a newly-added one
  is noticed rather than silently ignored.
- Exit codes: `0` pass, `1` failed check, `2` usage/unreachable.

**Verified working** against a local mock across five cases: all-present,
missing-optional (fails), missing-optional with `--allow-degraded` (passes),
missing-required (fails even with the flag), and unknown-integration (surfaced).
Two real bugs were found and fixed during that testing — a `curl` fallback that
produced `000000` instead of `000`, and shell variables not exported into
`process.env` for the parser.

The script only performs two HTTP GETs against public endpoints. It changes
nothing.

### Dependency checks

`/ready` reports *configuration*, not *reachability*. It cannot tell you Supabase
is configured-but-down. Genuine dependency health checking (outbound probes with
timeouts) does not exist and would be a backend code change — deferred past
freeze. In the meantime, downstream failures surface through `captureError` /
`captureAlert` and the alert rules in `06-Monitoring.md`.

### Smoke tests and post-deployment validation

- **Backend:** `scripts/verify-deployment.sh` immediately after every deploy.
- **Mobile:** `docs/testflight/04-Smoke-Test.md` (15 minutes, physical device).
- **Automated:** `.maestro/flows` `safe` tag — **authored but never executed**,
  so it is advisory, not a gate, until it first goes green.
- **Post-deployment monitoring:** `08-Release-Process.md`.

## Release Freeze classification

**Accepted — operational tooling.**

- **Change:** new `scripts/verify-deployment.sh`.
- **Reason:** `/ready` cannot distinguish a healthy instance from a
  mis-provisioned one by status code; no deployment verification existed.
- **Risk:** None. A standalone shell script that performs two HTTP GETs. Nothing
  imports it; it is not part of any build.
- **Regression risk:** None — it cannot affect the application or the backend.
- **Rollback:** delete the file.
- **Expected benefit:** a mis-provisioned deploy is caught by the operator
  before traffic reaches it, including the fail-open condition that is otherwise
  invisible.

**Rejected:** changing `/ready`'s status code (could break an unknown consumer);
adding a release workflow (needs credentials that do not exist); creating tags
retroactively (they would be fiction).
