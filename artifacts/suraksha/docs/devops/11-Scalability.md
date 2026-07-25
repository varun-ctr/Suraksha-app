# 11. Cost & Scalability

**No load test has been run and no production traffic exists.** Everything below
is derived from reading query patterns, index definitions, and external-API call
sites. There are no invented throughput numbers or cost estimates — where a
figure would be a guess, this document says so instead.

## Architectural shape

Two properties dominate scaling behavior, and both are favourable:

1. **The emergency path is client-local.** SOS activation, countdown, cancel,
   and journey timing all run on-device with no server round trip. Backend load
   scales with *persistence and dispatch*, not with the safety feature itself.
2. **Backend is stateless and autoscaled** (`.replit`:
   `deploymentTarget = "autoscale"`), with rate-limit state in Supabase rather
   than in-process — deliberately, so counters survive horizontal scaling.

The exceptions to (2) are the two per-process caches noted below.

## Readiness by scale

### ~1K users — ready

Nothing in the current design is expected to strain. Indexes from
`008_production_indexes.sql` cover the main list queries.

### ~10K users — likely fine; two things to watch

- **`rate_limit_counters` and `sos_idempotency_cache` are write-hot** and depend
  on the pg_cron cleanup job actually being enabled. If it silently never
  scheduled (`06-Monitoring.md`), these grow unbounded — a cleanup problem long
  before a throughput problem.
- **`get_overdue_journeys()` has no supporting index.** It LEFT JOINs `journeys`
  to `journey_escalations` filtering on `ended_at IS NULL`, `duration_minutes`,
  and a computed deadline. `008` adds no index for that predicate, and the
  function is intended to run **every 60 seconds**. At 10K users this is a
  repeated sequential scan on a growing table.

### ~100K users — three bottlenecks become real

- **Unbounded queries.** Only three `.limit()` calls exist in the entire data
  layer. Notably `db.profiles.select()` issues `select("*")` with **no filter and
  no limit** (`supabaseClient.ts:108-109`) — bounded only by RLS.
  `listForUser` on `sos_events`, `journeys`, and `community_reports`, and
  `/community-reports/mine`, are all index-covered but unbounded in row count. A
  long-tenured user's history grows without a ceiling.
- **Three DB round trips on the emergency path** before Twilio is touched (rate
  limit, idempotency read, idempotency write). Latency here is latency on the
  SOS dispatch path specifically.
- **Per-process caches degrade linearly with instance count.** The
  nearby-places cache (5-min, in-memory) and the `/sakhi/chat` limiter are both
  per-instance — cache hit rate falls and the effective chat limit becomes
  30 × N per hour.

### ~1M users — requires design work beyond this app

Not credible without: pagination throughout, a shared cache (Redis or
equivalent), a queue for SMS fan-out, and read replicas. That is a genuine
architecture programme, explicitly out of scope under Release Freeze and not
something to pretend is a configuration change.

## Cost drivers — per-request external calls

| Service | Multiplier | Note |
|---|---|---|
| **Twilio** | **N per SOS** (one per contact, `Promise.all`) | Up to 5× per event. The dominant emergency-path cost. |
| **OpenAI** | 1 per `/sakhi/chat`, `max_completion_tokens: 8192` | On a route that does **not enforce auth** — see `10-Infrastructure-Security.md`. Highest abuse-cost risk. |
| **Google Places** | 1 per uncached `/nearby-places` | 5-min in-memory cache keyed to 3-decimal coords; per-instance |
| **Resend** | 1 per OTP request | Rate-limited 5/hr per email, 20/hr per IP |
| **Supabase** | 3 round trips per SOS, 1 per rate-limited request | |

**The cost risk that compounds:** all rate limiting fails **open** when Supabase
is unavailable or misconfigured. During such a window, Twilio, OpenAI, and
Resend spend are simultaneously uncapped. Cost control and availability are
coupled — a Supabase incident is also a billing incident. `rate_limit_fail_open`
should page.

## Bottlenecks: code change vs. infrastructure change

| Bottleneck | Fix type | Freeze-appropriate? |
|---|---|---|
| Missing index for `get_overdue_journeys()` | **Infrastructure** (migration) | Yes in principle — but untestable here; needs DBA |
| Unbounded `listForUser` / `/mine` queries | **Code** (add `.limit()` + pagination) | No — API behavior change |
| `db.profiles.select()` unfiltered | **Code** | No — but verify whether it is even reachable; likely dead |
| Per-process `/sakhi/chat` limiter | **Code** (move to shared store) | No |
| Per-process nearby-places cache | **Infrastructure** (shared cache) | No |
| Twilio N× fan-out | **Code** (queue) | No |
| pg_cron cleanup not enabled | **Platform configuration** | **Yes — do this now** |
| Edge Function not scheduled | **Platform configuration** | **Yes — do this now** |
| Autoscale limits / DB tier | **Infrastructure** | Requires platform access |

Only the two platform-configuration items are actionable under freeze, and both
should be done before launch regardless of scale.

## What would need measuring

To replace reasoning with evidence: p50/p95 latency on `/sos/alert`; DB
connection-pool saturation under concurrency; growth rate of
`rate_limit_counters` (which also proves cleanup runs); nearby-places cache hit
rate across instances; and cost-per-active-user for Twilio, OpenAI, Places, and
Resend. The first-week checklist in `09-Release-Operations.md` captures the last
of these as the first real data point.

## Release Freeze classification

No scalability change was made. Everything actionable is either platform
configuration (do now) or a code change deferred past freeze. Optimising against
projected load with zero production traffic would be speculation, which this
phase's brief explicitly rejects.
