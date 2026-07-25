# 7. Release Notes

## v1.0.0 — App Store "What's New"

For a first release, Apple's convention is a short introduction rather than a
changelog.

```
Welcome to Suraksha.

One-tap SOS alerts to your trusted contacts with live location. Journey timers
so someone knows you arrived safely. A safety map, know-your-rights guides, and
a fake-call escape — all in 28 languages.

We'd love your feedback: support@suraksha.in
```

**Character count:** ~280. The limit is 4000, but the field is truncated in the
UI after a few lines — front-load anything important.

## Template for subsequent releases

```
WHAT'S NEW
• <User-visible capability, in user language>

IMPROVED
• <Improvement, described by what the user experiences>

FIXED
• <Fix, described by the symptom — not the code>

<Safety note — see below>
```

## The safety-note rule

**Every release note for this app states whether emergency features changed,
including when they did not.**

If SOS, journey, permissions, or notifications changed:
```
Note: this update changes how <feature> works. <One plain sentence.>
```

If nothing safety-relevant changed, say so explicitly:
```
No changes to emergency features in this update.
```

Silence is ambiguous, and for an app people rely on in an emergency, ambiguity
about whether SOS behaviour changed is a cost users bear. Saying "nothing
changed" takes one line.

## Worked example — a hypothetical v1.0.1

```
IMPROVED
• The active SOS screen now confirms when your emergency has been recorded on
  our servers, so you're not left guessing on a poor connection.
• VoiceOver users can now identify the SOS, Cancel, and I'm Safe buttons by
  name.

FIXED
• Setting a contact photo failed silently when permission was denied. It now
  tells you.
• Onboarding incorrectly said location is "never tracked in background." It now
  accurately explains that background access is used only during an active SOS
  or journey.

Note: no change to how SOS is triggered, how the countdown works, or how alerts
are sent. The new status indicator adds information — it does not change
behaviour.
```

That final note is the pattern worth copying: it names what changed *and* what
deliberately did not.

## Security and reliability fixes

**Never describe the failure mode.** "Improved reliability of emergency alerts"
is correct; naming what was broken tells an attacker where to look and tells
users their past alerts may have failed — usually without enough context for
either to act well.

For a fix with real user impact, prefer a direct notification (in-app or email)
over release notes, which most users never read.

## TestFlight notes vs. App Store notes

They serve different readers and should differ:

| | TestFlight | App Store |
|---|---|---|
| Audience | Testers | Users |
| Detail | High — what to hammer on | Low — user benefit |
| Known issues | Yes, listed | No |
| Length | Long is fine | Short |

TestFlight template: `docs/testflight/08-Release-Notes-Template.md`.

## Version numbering reminder

Marketing `version` in `app.config.ts` is also the **OTA runtime version**
(`policy: "appVersion"`). Bumping it creates a new runtime line and **stops OTA
delivery to everyone still on the old binary**. For a JS-only fix intended to
reach existing users, do not bump `version`
(`docs/production/02-EAS.md`).
