# 5. Post-Launch Roadmap

Categories: 🐛 Bug fix · 🏗 Infrastructure · 🔧 Technical debt · ✨ New feature

Release Freeze lifts when v1.0.0 is publicly launched and stable for one week.

---

## Immediate — Week 1 (post-launch)

Stabilisation only. **No feature work.**

| # | Item | Cat | Effort | Owner |
|---|---|---|---|---|
| 1 | Monitor per the first-hour/day/week checklists | 🏗 | Ongoing | SRE |
| 2 | Verify pg_cron cleanup is actually running (`SELECT * FROM cron.job;`) | 🏗 | 1h | Infra |
| 3 | Schedule `journey-deadline-check` Edge Function | 🏗 | 1h | Infra |
| 4 | Uptime monitor on `/healthz` | 🏗 | 2h | SRE |
| 5 | Hard spend caps: OpenAI, Twilio, Resend | 🏗 | 2h | Infra |
| 6 | Secrets → team vault | 🏗 | 2h | Infra |
| 7 | Adopt release tagging | 🔧 | 1h | VP Eng |
| 8 | Triage store reviews and support inbox daily | — | Ongoing | Support |
| 9 | Establish cost-per-user baseline | 🏗 | 4h | Infra |
| 10 | Fix anything launch surfaces | 🐛 | Reactive | All |

**~2 days of work plus monitoring.**

---

## Month 1

Close the gaps accepted for v1.0.0.

| # | Item | Cat | Effort |
|---|---|---|---|
| 11 | **Delete stale `app.json`** — confirmed dead config; a maintainer editing it sees no effect | 🔧 | 1h |
| 12 | Add `get_overdue_journeys()` index (runs every 60s, currently unindexed) | 🏗 | 2h |
| 13 | Move `.replit` credentials into Replit Secrets, then remove the block | 🏗 | 2h |
| 14 | Secret rotation policy + certificate expiry calendar | 🏗 | 4h |
| 15 | Restore drill #2 — establish a quarterly cadence | 🏗 | 4h |
| 16 | Promote Gitleaks + dependency audit to blocking once `.replit` is clean | 🔧 | 2h |
| 17 | Sentry source-map upload (needs `SENTRY_AUTH_TOKEN`) | 🏗 | 4h |
| 18 | Expand Maestro suite: logout, registration, community report | 🔧 | 1d |
| 19 | Full production dry run (`docs/operations/11-Dry-Run.md`) | 🏗 | 1d |
| 20 | Branch protection + GitHub production environment gate | 🏗 | 2h |

**~1 engineer-week.**

---

## Quarter 1

The two structural investments that unlock everything else.

| # | Item | Cat | Effort | Why now |
|---|---|---|---|---|
| 21 | **React-Native-capable test runner (Jest + RTL), then test `SafetyContext.tsx`** | 🔧 | **2–3 weeks** | 819 lines of SOS/journey orchestration with zero coverage — the highest-value engineering investment available |
| 22 | Extract `hasPremiumEntitlement` into a dependency-free module; test it | 🔧 | 1d | Currently unimportable by the test runner |
| 23 | **Audit logging** — table + write paths for privileged actions | 🔧 | 1w | After a credential leak, what was accessed is currently undeterminable |
| 24 | Move `/sakhi/chat` limiter to the shared store; **enforce auth** | 🔧 | 3d | Unauthenticated paid OpenAI call; 30/hr × N instances |
| 25 | Pagination on all `listForUser` paths | 🔧 | 3d | Unbounded queries bite at ~100K |
| 26 | Recolour `textFaint` token (2.54:1, fails WCAG AA) with device verification | 🔧 | 3d | Broad blast radius; needs visual checking |
| 27 | VoiceOver focus management for modals/sheets | 🔧 | 3d | Needs real-device validation |
| 28 | Client API latency/failure telemetry (PII-reviewed payload) | 🏗 | 1w | The remaining monitoring gap |
| 29 | Contract tests between app and `api-server` | 🔧 | 1w | Silent drift risk |
| 30 | Expo SDK bump — clears ~38 build-tool advisories | 🔧 | 1w | Blocked during freeze |

**~8–10 engineer-weeks.**

---

## Version 1.1

First release with user-visible change. **Localisation-led** — the most
visible quality gap in a 28-locale app.

| # | Item | Cat | Effort |
|---|---|---|---|
| 31 | **Localise `app/login.tsx`** (~60 hardcoded strings incl. all validation errors) | 🔧 | 1w |
| 32 | Localise auth error messages in `useLoginScreen.ts` / `authService.ts` | 🔧 | 2d |
| 33 | Legal text beyond English + Hindi (needs translated legal copy) | 🔧 | External |
| 34 | Pluralisation support in the i18n layer (Arabic 6 forms, Russian 3) | 🔧 | 1w |
| 35 | `timeAgo` localisation beyond en/hi | 🔧 | 2d |
| 36 | Locale-correct date/time in emergency SMS (currently hardcoded `en-IN`) | 🔧 | 2d |
| 37 | Fill the ~27-key gap across 26 locales | 🔧 | External |
| 38 | RTL layout verification on device (Arabic/Urdu/Farsi) | 🔧 | 3d |
| 39 | In-app reauthentication for account deletion (`requires-recent-login` dead end) | 🐛 | 2d |
| 40 | Offline queue for community reports | ✨ | 1w |
| 41 | Contact-sync retry queue (silent local/remote divergence) | 🐛 | 3d |
| 42 | Compass / recenter control on the map | ✨ | 2d |
| 43 | Reposition SOS button to a fixed thumb-zone position (device-validated) | 🔧 | 3d |

**~6–8 engineer-weeks.**

---

## Version 2.0

Strategic. Each needs product definition before estimation.

| # | Item | Cat |
|---|---|---|
| 44 | Delivery confirmation for emergency alerts (receipts) | ✨ |
| 45 | iPad support (currently `supportsTablet: false`) | ✨ |
| 46 | Apple Watch companion — genuinely compelling for one-tap SOS | ✨ |
| 47 | Live Activities / Dynamic Island for active SOS and journey | ✨ |
| 48 | Trusted-contact companion view (see the journey without the full app) | ✨ |
| 49 | Shared cache (Redis) + SMS queue — required beyond ~100K users | 🏗 |
| 50 | Read replicas and connection pooling | 🏗 |
| 51 | Multi-region deployment | 🏗 |
| 52 | Typography and spacing token system (340+ raw `fontSize` literals) | 🔧 |
| 53 | Reconsider the raised FAB tab against iOS HIG | 🔧 |

---

## Sequencing principle

Weeks 1 and Month 1 are almost entirely **infrastructure and debt** — closing
what launched with known gaps. Q1 is the **testing and forensics** investment.
Feature work starts at v1.1, and even there it is localisation-led.

Resist inverting this. The temptation after a successful launch is to build
features on top of a foundation whose most important file still has no tests
and whose privileged actions leave no audit trail. Items 21 and 23 are the ones
that get quietly deferred forever if they are not scheduled now.
