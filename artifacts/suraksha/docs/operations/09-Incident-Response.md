# 9. Incident Response

Entirely new in this phase — no incident-management framework existed in this
repository.

## Severity matrix

Severity is driven by **impact on emergency features**, not by how many users
complain. A cosmetic bug affecting everyone is Sev 3; a broken SOS affecting a
few is Sev 1.

| Sev | Definition | Examples | Response | Comms |
|---|---|---|---|---|
| **1** | Emergency features unavailable, or confirmed data loss / security breach | Crash on launch; SOS cannot trigger or cancel; SOS alerts not dispatching; journey escalation failing; service-role key leaked; user data lost | **Immediate**, 24/7. Page on-call. All hands as needed. | Users notified; status update within 1h |
| **2** | Core non-emergency feature broken, or emergency features degraded with a working fallback | Sign-in broken; backend down (SOS still works locally, manual contact buttons available); automatic SMS failing while manual works; crash-free 95–99% | Business hours; same-day if during the day | Users notified if visible |
| **3** | Feature degraded, workaround exists | Maps not loading; Sakhi chat down; nearby-places 503; purchases failing | Next business day | Known-issues list |
| **4** | Cosmetic or minor | Untranslated string; layout imperfection; minor UX confusion | Backlog | None |

**Automatic Sev 1, no debate:** any `sos_alert_dispatch_failed`; crash on
launch; confirmed exposure of a high-privilege credential.

**The Sev 1/2 distinction that matters most here.** A backend outage feels like
Sev 1 and usually is not: SOS activation, countdown, and cancellation are
entirely local, and manual call/SMS/WhatsApp buttons remain. That is Sev 2. But
a crash on launch *is* Sev 1 precisely because it makes that local path
unreachable. Getting this backwards in either direction is costly — panic in one
case, under-response in the other.

## Escalation matrix

| Time | Sev 1 | Sev 2 |
|---|---|---|
| 0 min | On-call paged | On-call notified |
| 15 min | No ack → secondary on-call | — |
| 30 min | No ack → engineering lead | No ack → engineering lead |
| 1 h | Unresolved → engineering lead engaged; consider rollback | Unresolved → lead notified |
| 2 h | Unresolved → CTO/owner; user comms drafted | — |
| 4 h | Unresolved → external support (Supabase/Expo/Apple) engaged | Escalate to Sev 1 if worsening |

**Roles.** Small team, so one person often wears several hats — name them
explicitly at incident start anyway, because "everyone is responding" reliably
means nobody is deciding.

- **Incident Commander** — decides; does not debug. Owns the timeline and comms.
- **Operations** — executes rollback/restore.
- **Communications** — user-facing updates.

**Requires platform setup:** an actual paging mechanism. None is configured
(`06-Monitoring.md`). Today, "page on-call" is aspirational.

## On-call checklist

**Before your shift**
- [ ] Access confirmed: Sentry, Supabase, Replit, Expo, App Store Connect, Play
      Console
- [ ] Alerts reach your phone — **test it, don't assume**
- [ ] Runbooks skimmed (`docs/devops/07-Runbooks.md`, `07-Runbooks.md`)
- [ ] Current release + known issues understood
- [ ] **Know today's rollback path.** If OTA is inert, know that before you need
      it, not during.

**On alert**
- [ ] Acknowledge within target (5 min Sev 1)
- [ ] **First question: can users still trigger and cancel an SOS?** Everything
      else follows from the answer.
- [ ] Declare severity
- [ ] Start the timeline (template below) — timestamps now, prose later
- [ ] Follow the matching runbook
- [ ] Escalate per the matrix — escalating early is not failure
- [ ] Communicate per the template

**After**
- [ ] Timeline complete
- [ ] Postmortem scheduled within 48h (Sev 1/2)
- [ ] Follow-ups filed
- [ ] Handover documented if unresolved

## Incident timeline template

Fill in **as it happens**. Reconstructed timelines are unreliable, and the gaps
are always in the part that mattered.

```markdown
# Incident <ID> — <short title>

Severity: <1-4>     Status: <investigating|identified|monitoring|resolved>
Commander: ______   Started: <UTC>   Resolved: <UTC>

## Impact
- Users affected: <estimate + how estimated>
- Features affected: <list>
- **Emergency features affected: <YES/NO>**   <- answer first
- Data loss: <yes/no/unknown>

## Timeline (UTC)
| Time | Event | Actor |
|------|-------|-------|
| 00:00 | Alert fired: <alert> | Sentry |
| 00:03 | Acknowledged | <name> |
| 00:08 | Declared Sev <n> | <name> |
| 00:15 | <action> | <name> |
| ...   | | |

## Root cause
<What actually happened. Mechanism, not blame.>

## Resolution
<What fixed it, and how it was verified.>

## Follow-ups
| # | Action | Owner | Priority |
|---|--------|-------|----------|
```

## Postmortem template

Blameless. The question is what made the failure *possible*, not who typed it.

```markdown
# Postmortem — <incident> (<date>)

## Summary
<Two or three sentences: what broke, who was affected, how long.>

## Impact
Duration: ______   Users: ______   Emergency features affected: ______
Data loss: ______  Revenue/cost: ______

## Root cause
<Mechanism. Go past "a bad deploy" to what allowed it through.>

## Detection
- How was it found? <alert / user report / chance>
- Time to detect: ______
- **Should an existing alert have caught this? If not, that is a follow-up.**
- If a user found it before monitoring did, that is the headline finding.

## Response
- Time to acknowledge / mitigate / resolve: ______
- What went well:
- What was harder than it should have been:

## Contributing factors
- [ ] Gap in test coverage
- [ ] Gap in monitoring
- [ ] Gap in the regression gate
- [ ] Missing/incorrect runbook
- [ ] Rollback slower than expected   <- expect this one until `eas init` is done
- [ ] Environment isolation gap       <- expect this one until staging exists
- [ ] Other:

## Follow-ups
| # | Action | Owner | Due | Priority |
|---|--------|-------|-----|----------|

## Timeline
<Attach the incident timeline.>
```

## Communication templates

**Initial (within 1h for Sev 1)**
```
We're aware of an issue affecting <feature> and are investigating.

Emergency SOS features are <working normally / affected — see below>.

Next update by <time>.
```

**Update**
```
Update on <issue>: we've identified <cause> and are <action>.
Emergency SOS features are <status>.
Next update by <time>.
```

**Resolution**
```
This is resolved as of <time>. <One line on cause.>
<What we're doing so it doesn't recur.>
Thank you for your patience.
```

**Rules for a safety app.** State emergency-feature status in *every* message,
including when unaffected — silence reads as "affected." Never say "the app is
down" when SOS still works locally; a user who believes SOS is unavailable may
not try it when they need it. Never speculate about cause before it is
established.

**No user-communication channel currently exists.** Establishing one — in-app
notice, email list, or status page — is an operational prerequisite for
launch, not a nice-to-have.

## Release Freeze classification

No code change. Pure operational process.

**Deferred to platform:** paging/on-call tooling; a status page or equivalent
user-communication channel.
