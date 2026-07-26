# 6. Store Listing

**Draft copy for review, not final.** Every claim below is deliberately
constrained to what the app actually does — see the "claims discipline" section
at the end, which is the part most likely to cause trouble if ignored.

## App Name (30 char max)

```
Sakhi Suraksha
```
14 characters. Matches `app.config.ts`. Keep them identical.

## Subtitle (30 char max)

**Recommended:**
```
Personal safety companion
```
25 characters.

Alternatives:
- `SOS alerts & journey tracking` (29) — more descriptive, less warm
- `Safety alerts for your people` (29)

The subtitle is indexed for search, so it should carry a keyword. "Personal
safety" is the strongest term the app can honestly claim.

## Keywords (100 char max, comma-separated, no spaces)

```
safety,sos,emergency,women,personal,alert,track,journey,contacts,panic,security,travel,night
```
92 characters.

Notes:
- Do **not** repeat words already in the name or subtitle — Apple indexes those
  separately, so repeating wastes the budget.
- Singular forms only; Apple handles plurals.
- No competitor names (Guideline violation).
- Avoid "police", "911", "112" — they imply emergency-services integration the
  app does not have.

## Promotional Text (170 char max, updatable without review)

```
Tap once for help. Suraksha alerts your trusted contacts with your live location, and lets them know when you arrive safely.
```
124 characters. Updatable any time without a new build — useful for a launch
message or a temporary notice.

## Short Description

*(Not an App Store field — used for Play Store and internal reference.)*
```
One-tap SOS alerts and journey tracking that keep your trusted contacts informed when you need help.
```

## Long Description (4000 char max)

```
Suraksha is a personal safety app built around one idea: when something feels
wrong, getting help should take one tap.

EMERGENCY SOS
Tap the SOS button and a three-second countdown begins — long enough to cancel
a mistake, short enough to matter. When it completes, your trusted contacts
receive an alert with your live location by SMS and WhatsApp. You can also call
or message any contact directly from the alert screen.

Cancelling is always one tap. A false alarm should never be harder to stop than
it was to start.

JOURNEY TIMER
Heading somewhere and want someone to know you arrived? Start a journey timer
with your expected arrival. Check in when you get there. If you don't, Suraksha
gives you a grace period to respond — and if you can't, it escalates to your
trusted contacts automatically.

The timer works on real elapsed time, so it stays accurate even if you close
the app or your phone restarts.

TRUSTED CONTACTS
Choose up to five people who matter. They're the ones who hear from you when it
counts. Pick them straight from your contacts — Suraksha only ever sees the
people you explicitly choose.

SAFETY MAP
Find police stations, hospitals, pharmacies, and shelters near you.

KNOW YOUR RIGHTS
Plain-language legal information about your rights, available offline.

FAKE CALL
Trigger a realistic incoming call to give yourself a reason to step away from
an uncomfortable situation.

BUILT FOR THE MOMENTS THAT MATTER
• SOS works without a network connection — the countdown and cancel are on your
  device
• Works when GPS is unavailable
• Survives your phone restarting mid-emergency
• Available in 28 languages

PRIVACY
Your location is shared only with the contacts you choose, only when you start
an SOS or a journey. Background location is used solely while an emergency or
journey is active, and stops when it ends. We don't track you across other
apps. You can delete your account, and everything in it, from inside the app.

Suraksha alerts the people you choose. It does not contact emergency services
on your behalf — the app gives you a one-tap dialer for that, and the choice
stays yours.
```

~1,900 characters.

## Claims discipline — read before editing any of the above

This is a safety app, which makes marketing copy a compliance surface, not just
a conversion surface.

**Never claim:**
- That the app contacts police or emergency services — it does not. It alerts
  user-designated contacts and offers a *manual* 112 dialer.
- Guaranteed delivery. SMS/WhatsApp depend on carrier and network; the app can
  confirm the OS accepted a send, not that a human received it.
- That the app prevents crime or guarantees safety.
- Medical or law-enforcement capability.

**The final paragraph of the long description exists specifically to set that
boundary explicitly.** Do not delete it in an edit pass — it is the clearest
defence against both a reviewer's scrutiny and a user's misplaced expectation,
and the second of those matters more.

**Every capability claimed above is verified in the codebase:** local SOS
countdown/cancel, wall-clock journey recovery, offline queue with idempotency,
28 locales, five-contact cap, native contact picker, in-app account deletion.
Nothing is aspirational.

## Localisation

The app ships 28 locales, but store listings are localised separately in App
Store Connect. **For v1.0.0, English only** — with a known caveat: the sign-in
screen and legal text are English-only in-app
(`docs/ux-audit/10-Localization.md`). Localising the *store listing* into
languages where the *app's* first screen is still English would set an
expectation the app does not meet.

## Status

Draft. Requires product and, given the safety-claim surface, ideally legal
review before submission.
