# 10. Scalability Validation

> Full bottleneck analysis with file:line evidence is in
> `docs/devops/11-Scalability.md`. **New here:** the code / infrastructure /
> operational split this phase's Section 11 asks for.

**No load test has been run and no production traffic exists.** Everything below
derives from query patterns, index definitions, and external-API call sites. No
invented throughput or cost figures.

## Readiness by scale

| Scale | Verdict | Binding constraint |
|---|---|---|
| **1,000** | ✅ Ready | None identified |
| **10,000** | ⚠️ Likely fine, two watch items | `get_overdue_journeys()` runs every 60s with **no supporting index**; write-hot tables depend on a pg_cron job that may never have been scheduled |
| **100,000** | ❌ Not ready | Unbounded queries; 3 DB round trips on the emergency path; per-process caches |
| **1,000,000** | ❌ Not credible | Needs pagination, shared cache, SMS queue, read replicas — an architecture programme, not configuration |

## Code limitations

Fixable only by changing application/backend code. **All deferred past freeze.**

| # | Limitation | Bites at |
|---|---|---|
| 1 | Only three `.limit()` calls exist across the whole data layer. `listForUser` on `sos_events`, `journeys`, `community_reports`, and `/community-reports/mine` are all unbounded — a long-tenured user's history grows without ceiling. | 100K |
| 2 | `db.profiles.select()` issues `select("*")` with **no filter and no limit**, bounded only by RLS. Worth checking whether it is even reachable — it may be dead code. | 100K |
| 3 | Three DB round trips on `/sos/alert` before Twilio is touched (rate limit, idempotency read, idempotency write). This is latency on the emergency dispatch path specifically. | 100K |
| 4 | `/sakhi/chat` limiter is a per-process `Map` → effective limit 30/hr × N instances. Also does not enforce auth. | 10K+ |
| 5 | Twilio fan-out is N sequential-ish calls per SOS in a `Promise.all`, with no queue. | 100K |
| 6 | Nearby-places cache is per-process; hit rate degrades linearly with instance count. | 100K |

## Infrastructure limitations

Fixable by configuration or migration, without touching application logic.

| # | Limitation | Type | Priority |
|---|---|---|---|
| 1 | **No index supports `get_overdue_journeys()`** — it LEFT JOINs `journeys` to `journey_escalations` filtering on `ended_at IS NULL`, `duration_minutes`, and a computed deadline, and is intended to run every 60 seconds. `008_production_indexes.sql` adds nothing for this predicate. | Migration | **High** |
| 2 | pg_cron may never have been scheduled — `003` wraps `cron.schedule` in an exception handler that silently skips if the extension is absent. Write-hot tables then grow unbounded. | Platform | **High** |
| 3 | `journey-deadline-check` Edge Function is scheduled by nothing in the repo. | Platform | **High** |
| 4 | No shared cache (Redis or equivalent) for the per-process caches above. | Infrastructure | Medium |
| 5 | Supabase tier / connection-pool limits unknown. | Platform | Medium |
| 6 | Backend runs on a `*.replit.dev` **dev** domain; autoscale ceiling unknown. | Infrastructure | Medium |
| 7 | Single environment — load testing would hit production. | Infrastructure | **High** |

Items 2 and 3 are the ones to do now: both are platform configuration, both fail
*silently*, and both are cheap to verify.

## Operational limitations

Neither code nor infrastructure — capacity to run the system.

| # | Limitation |
|---|---|
| 1 | **No load testing is possible** without a staging environment. Any test today hits production data and burns production quota. |
| 2 | **No capacity baseline.** No p50/p95 latency, no connection-pool utilisation, no cost-per-user. First real data arrives in the first-week checklist. |
| 3 | **No cost alerting** (`06-Monitoring.md`). Compounded by rate limiting failing open — a Supabase incident is simultaneously a billing incident. |
| 4 | **No autoscaling policy** defined or verified. |
| 5 | **No on-call capacity** for the alert volume that scale would bring. |
| 6 | **No database growth monitoring**, so the unbounded-table risk would surface as an outage rather than a trend. |

## The scaling risk specific to this app

Most apps degrade gracefully under load: pages get slower. Here, the coupling
between rate limiting and cost control means **the failure mode under stress is
financial and safety-relevant simultaneously.** If Supabase saturates, rate
limiting fails open, and at that moment Twilio/OpenAI/Resend spend is uncapped
*and* SOS deduplication is off — meaning duplicate emergency SMS to real
contacts.

That is a stronger argument for the cost alerts in `06-Monitoring.md` than any
throughput number would be.

## Recommended sequence

1. **Now (platform):** verify pg_cron; schedule the Edge Function; enable cost
   alerts.
2. **Before 10K (migration):** add the `get_overdue_journeys()` index.
3. **Before 100K (post-freeze code):** pagination on all `listForUser`
   paths; move the `/sakhi/chat` limiter to the shared store; enforce auth there.
4. **Before 1M:** architecture programme — out of scope for this app's current
   stage, and stating otherwise would be speculation.

## Release Freeze classification

No scalability change was made. Optimising against projected load with zero
production traffic would be speculation, which this phase's brief rejects.

**Rejected:** adding `.limit()` (API behaviour change); moving the chat limiter
(code change); adding the missing index (migration — untestable here, needs a
DBA; recorded as an infrastructure task). **Actionable now:** items 2 and 3 of
the infrastructure table, both pure platform configuration.
