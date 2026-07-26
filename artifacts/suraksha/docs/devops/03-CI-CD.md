# 3. CI/CD Pipeline

## What existed before this phase

`.github/workflows/ci.yml` — one job, `typecheck-and-test`, running on PRs and
pushes to `main`, with `cancel-in-progress` concurrency. It ran exactly two
checks:

- `pnpm run typecheck` (composite lib build + every workspace package)
- `pnpm -r --if-present run test`

## The gap — evidence-based

Four of the checks this project relies on were **not** enforced by CI, meaning a
change could break them and still merge green:

| Check | Runs locally | Ran in CI before | Consequence |
|---|---|---|---|
| ESLint | yes | **no** | A lint error — including an `import/no-restricted-paths` architecture-boundary violation — would merge |
| Circular dependencies | yes | **no** | A dependency cycle would merge |
| Build verification | yes | **no** | A bundle-breaking change would merge |
| Dependency audit | never run | **no** | No visibility on advisories |

The ESLint gap is the sharpest of the four. That rule set is what enforces the
feature-first architecture boundary (`shared/` must not import `features/`), and
it caught a real accidental violation during the UX & Accessibility phase — but
only because a human ran it locally. CI would have let it through.

## What this phase added

All four checks are now enforced. The three that pass today are blocking; the
one that does not is explicitly report-only.

**Blocking, added as steps to the existing job** (deliberately not new jobs —
each new job pays a fresh `pnpm install`, and the existing file's own comment
shows CI-minute cost is a stated concern):

```yaml
- name: Lint
  run: pnpm --filter @workspace/suraksha run lint

- name: Circular dependencies
  working-directory: artifacts/suraksha
  run: npx --yes madge@8.0.0 --circular --extensions ts,tsx .

- name: Build verification (web export)
  working-directory: artifacts/suraksha
  run: pnpm exec expo export --platform web
```

Two deliberate choices worth recording:

1. **`--filter @workspace/suraksha` rather than `-r --if-present`.** Only that
   package defines a `lint` script today. An explicit filter fails loudly if
   that assumption changes; `--if-present` would silently skip a new package
   that gained linting.
2. **madge via `npx --yes madge@8.0.0`, not a devDependency.** Adding it to
   `package.json` would touch `pnpm-lock.yaml` — a dependency-graph change while
   the repo is under Release Freeze. Pinning the version keeps the run
   reproducible without altering the lockfile. The tradeoff (an on-demand fetch
   per CI run) is noted in the workflow itself.

**Non-blocking, added as a separate job:**

```yaml
dependency-audit:
  # ... step captures pnpm audit's exit code and writes it to
  #     $GITHUB_STEP_SUMMARY instead of failing
```

### How "non-blocking" is implemented, and why it was changed

Originally this job carried `continue-on-error: true` at the **job** level.
That keeps the *workflow* conclusion green — but GitHub still renders the
**check run** on the PR as ❌. On PR #29 the result was a permanently red
"Dependency audit (report-only)" check sitting next to a genuinely red
"Typecheck & test" check, with nothing to distinguish them.

A check that is red by design teaches reviewers to ignore red checks. The audit
step now swallows its own exit code and reports through the job summary, so the
job is green and the advisory count is one click away. **A red check on this
repository means something is actually broken.**

## Why the audit gate is not blocking — and why that is the honest choice

`pnpm audit --audit-level=high` currently reports **40 advisories: 1 critical,
21 high, 15 moderate, 3 low.** Making it blocking would fail every build from
the moment it merged.

The composition matters more than the count. Verified by inspecting the
dependency paths:

| Advisory | Path | Class |
|---|---|---|
| `tar` (**critical**) | `@expo/cli > tar` | Build tool |
| `brace-expansion` | `@expo/cli > minimatch` | Build tool |
| `js-yaml` | `@expo/cli > @expo/xcpretty` | Build tool |
| `postcss` | `@expo/cli > @expo/metro-config` | Build tool |
| `shell-quote` | `react-native > react-devtools-core` | Dev tool |
| `vite` | `mockup-sandbox > vite` | Build tool, non-shipping package |
| `fast-uri` | `api-spec > orval` | Build tool |
| **`fast-xml-parser`** | `api-server > firebase-admin > @google-cloud/storage` | **Backend runtime** |
| **`linkify-it`** | `suraksha > react-native-markdown-display > markdown-it` | **Mobile runtime** |

Nearly all of it is build tooling that never ships. Two are not, and those are
the ones worth attention:

- **`fast-xml-parser`** sits in the production backend's runtime tree via
  `firebase-admin`. Entity-expansion reset on repeated DOCTYPE declarations.
- **`linkify-it`** ships in the mobile binary via the markdown renderer.
  Quadratic-complexity link scanning — reachable, in principle, by
  attacker-influenced text rendered in chat.

Both are DoS-class, neither is remote code execution, and **neither is
independently upgradable**: they are transitive dependencies whose resolution is
controlled by `firebase-admin` and `react-native-markdown-display` respectively.
Clearing the bulk of the list would require bumping the Expo SDK — categorically
prohibited under Release Freeze and far riskier than the advisories it clears.

So the gate would fail every build for a condition nobody is permitted to fix.
It runs, it reports, a human reads it, and it becomes blocking once the
post-freeze dependency cleanup lands. That reasoning is written into the
workflow file itself so the next person does not "fix" it by deleting it.

## What CI still does not do — and should not yet

| Missing | Why it is correctly absent |
|---|---|
| Backend tests as a distinct gate | Already covered — `pnpm -r --if-present run test` picks up `api-server`'s suite |
| E2E (Maestro) | Requires a device/emulator and a built binary. The suite has never been executed (`docs/testflight/`), so wiring it into CI would enforce a gate nobody has seen pass. |
| Native EAS build | Needs signing credentials. Belongs in a release workflow, not on every PR. |
| Release artifact generation | No release workflow exists. See "Recommended, not implemented". |
| Secret scanning | Recommended below. |

## Recommended, not implemented this phase

A `release.yml` workflow (manual `workflow_dispatch`) that runs the full gate,
then `eas build --profile production`, then `eas submit`. **Not created**
because it would need `EXPO_TOKEN` and Apple/Play credentials in GitHub Secrets
— none of which exist yet (`02-Secrets.md`) — and a workflow that cannot run is
worse than an honest gap. It also duplicates `eas.json`, which already does this
correctly when invoked by a human.

Secret scanning (gitleaks or GitHub's native push protection) would have caught
the `.replit` credentials documented in `02-Secrets.md` at commit time. This is
a **platform configuration** change (repository settings) rather than a workflow
change, and is recommended there.

## Release Freeze classification

- **Classification:** Accepted — build infrastructure (explicitly permitted by
  this phase's Section 3).
- **Reason:** Four checks the project depends on were unenforced; a regression in
  any of them could merge green.
- **Risk:** None to application behavior. CI-only; no application file, no
  dependency, and no lockfile entry was touched.
- **Regression risk:** None to the app. The realistic CI-side risk is a
  transient network failure on the `npx madge` fetch, which fails the run rather
  than passing it incorrectly.
- **Rollback:** `git revert` the workflow change.
- **Expected benefit:** Lint, circular-dependency, and build-verification
  regressions are now caught before merge instead of relying on a human
  remembering to run them.
