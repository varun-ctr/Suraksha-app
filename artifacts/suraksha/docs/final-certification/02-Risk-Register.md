# 2. Risk Register — Suraksha v1.0.0

**Evidence classes** used throughout: **[V]** Verified from repository ·
**[C]** Requires console access · **[D]** Requires a real device ·
**[T]** Requires production traffic

## Top 20 launch risks, ranked

| # | Risk | Prob. | Impact | Owner | Mitigation | Status |
|---|---|---|---|---|---|---|
| **1** | **No environment separation** — every test writes to the table that would hold real emergencies **[V]** | Certain | Critical | Head of Infra | Migration plan Phases A–C (`docs/operations/01-Environments.md`) | **OPEN — blocker** |
| **2** | **No working rollback** — OTA inert (`easProjectId` placeholder) and no prior build to re-promote **[V]** | Certain | Critical | Head of Infra | `eas init`, then demonstrate publish + rollback | **OPEN — blocker** |
| **3** | **No alerting** — 50 telemetry events emit, nothing watches **[V/C]** | Certain | Critical | SRE Manager | Configure Sentry rules; **test each P1 by firing it** | **OPEN — blocker** |
| **4** | **Backups unverified; restore never rehearsed** — RPO unknown **[C]** | High | Critical | Head of Infra | Confirm tier, enable PITR, run the drill | **OPEN — blocker** |
| **5** | **Rate limiting + SOS idempotency fail open silently** — a deploy missing the service-role key removes abuse protection *and* SOS dedup, permitting duplicate emergency SMS **[V]** | Medium | Critical | VP Engineering | Make `rate_limit_fail_open` a paging alert | **OPEN** |
| **6** | **`journey_escalations` / `app_users` lack RLS** — a record of which users had a safety escalation **[V]** | Medium | High | Head of Security | Short migration + re-run `verify_backend_hardening.sql` | **OPEN** |
| **7** | **E2E suite never executed** — 10 flows authored, zero runs **[V]** | Certain | High | VP Engineering | Run on device; fix selectors; promote gate to blocking | **OPEN** |
| **8** | **`SafetyContext.tsx` (819 lines) has zero test coverage** — the SOS/journey state machine **[V]** | Certain | High | Mobile Eng Mgr | Post-freeze: RN-capable test runner | **ACCEPTED for v1.0.0** |
| **9** | **Background-location review notes not written** — the likeliest App Store rejection path **[C]** | High | High | Apple Release Mgr | Use the template in `docs/appstore/08-LaunchChecklist.md` | **OPEN — blocker** |
| **10** | **No demo account for App Review** — most functionality is behind sign-in **[C]** | High | High | Apple Release Mgr | Create; add to review notes | **OPEN — blocker** |
| **11** | **Minimum iOS version unknown** — no `deploymentTarget`, no `ios/` dir **[C]** | Certain | High | Apple Release Mgr | `expo prebuild`; read `ios/Podfile` | **OPEN — blocker** |
| **12** | **Premium ship/no-ship decision unmade** **[V]** | Certain | Medium | VP Product | Decide; if no, remove the entry point | **OPEN — blocker** |
| **13** | **UGC / Guideline 1.2 obligations unassessed** — community reports are user-submitted **[C]** | Medium | High | VP Product | Confirm moderation/report/block satisfies 1.2 | **OPEN** |
| **14** | **pg_cron may never have been scheduled** — migration `003` skips silently if the extension is absent; write-hot tables then grow unbounded **[C]** | Medium | High | Head of Infra | `SELECT * FROM cron.job;` | **OPEN** |
| **15** | **`journey-deadline-check` Edge Function scheduled by nothing in the repo** — server-side overdue escalation may not run at all **[V/C]** | Medium | High | Head of Infra | Schedule at `* * * * *` in Supabase | **OPEN** |
| **16** | **`/sakhi/chat` is an unauthenticated paid OpenAI call** with a per-process limiter (30/hr × N instances) **[V]** | Medium | Medium | VP Engineering | Hard spend cap now; enforce auth post-freeze | **OPEN** |
| **17** | **No audit logging** — after a credential leak, what was accessed is undeterminable from app data **[V]** | Low | High | Head of Security | Post-v1 audit table | **ACCEPTED for v1.0.0** |
| **18** | **Login screen entirely unlocalized** (~60 strings) in a 28-locale app **[V]** | Certain | Medium | VP Product | v1.1 localisation pass | **ACCEPTED for v1.0.0** |
| **19** | **Real emergency delivery never validated end-to-end** — SMS/WhatsApp to a real device **[D]** | Medium | Critical | Mobile Eng Mgr | Device test with tester-owned numbers | **OPEN — blocker** |
| **20** | **Two dependency advisories in runtime chains** (`fast-xml-parser` via `firebase-admin`; `linkify-it` via markdown renderer), neither independently upgradable **[V]** | Low | Medium | Head of Security | Post-freeze with the Expo SDK bump | **ACCEPTED for v1.0.0** |

## Risks explicitly assessed and *not* in the top 20

| Risk | Why it ranks lower |
|---|---|
| Credentials in `.replit` | Publishable-class keys that ship in every binary by design. Real cost is rotation friction, not exposure. **P2, not a breach.** |
| No staging Firebase | Lower blast radius than Supabase; auth is the least destructive to share. |
| `app.json` stale/shadowed | Confirmed dead config. A trap for maintainers, not a runtime risk. |
| Splash screen reuses the icon | Cosmetic. |
| No pluralization across 28 locales | Grammatical imperfection, not failure. |
| Missing `get_overdue_journeys()` index | Bites at ~10K users, not at launch. |
| iPad unsupported | Deliberate (`supportsTablet: false`). |

## Concentration analysis

Of the top 20: **11 are infrastructure/console**, 4 are product/business
decisions, 3 are testing gaps, and **2 are code-level** — both of which are
accepted for v1.0.0 with documented reasoning.

That distribution is the finding. Sixteen engineering certifications drove
application risk down until the dominant remaining risk is operational. The
organisation's next investment should not be more engineering audit.

## The compound risk worth naming separately

Risks 1, 2, 3, and 4 interact badly. In a first-release incident today you would
be: debugging against production because there is no staging (1), unable to roll
back quickly (2), having learned about the problem from a user rather than an
alert (3), and unable to restore if data were damaged (4).

Each alone is tolerable. Together they mean **the first production incident
would be handled with no safety net at all** — in an application people may be
relying on during an actual emergency. That combination, not any single item, is
what makes this GO WITH CONDITIONS rather than GO.
