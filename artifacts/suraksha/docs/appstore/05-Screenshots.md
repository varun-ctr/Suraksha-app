# 5. Screenshot Plan

## Required sizes

`supportsTablet: false` — **iPhone only, no iPad screenshots needed.**

| Display | Resolution (portrait) | Represents | Required |
|---|---|---|---|
| **6.7" / 6.9"** | 1290×2796 | iPhone 14–16 Pro Max | ✅ **Mandatory** |
| **6.5"** | 1242×2688 | iPhone 11 Pro Max / XS Max | ✅ **Mandatory** |
| 5.5" | 1242×2208 | iPhone 8 Plus | ⚠️ Only if supporting older devices |

Apple scales the 6.7" set down for sizes you do not supply, so 6.7" + 6.5"
covers the modern lineup. The app is portrait-only, so no landscape sets.

**Up to 10 per size; 3–5 is the practical sweet spot** — most users see only the
first two or three in search results.

## Suggested order

Ordering is deliberate: the first two carry almost all the weight.

### 1 — SOS (Home) — *the most important screenshot*
**Screen:** Home with the SOS button prominent.
**Caption:** "Emergency help in one tap"
**Why first:** it is the product. A user scanning search results should
understand the app in one glance.
**Note:** show the idle state, not an active alert — an in-progress emergency
reads as alarming rather than reassuring.

### 2 — Journey timer
**Screen:** Journey Timer card, active with a destination and countdown.
**Caption:** "Let someone know you got there safely"
**Why second:** the second core feature and the clearest differentiator from a
plain panic-button app.

### 3 — Trusted contacts
**Screen:** Trusted Contacts with 2–3 entries.
**Caption:** "Your people, alerted instantly"
**Why:** answers "who gets told?" — the first question users ask.

### 4 — Safety map
**Screen:** Map with nearby police/hospital markers.
**Caption:** "Find help nearby"
**Why:** visually strongest screen; demonstrates real utility.

### 5 — Privacy / control
**Screen:** Settings or the onboarding location step showing the disclosure.
**Caption:** "Your location stays yours"
**Why:** a safety app lives on trust, and location permissions are the top user
objection. Also reinforces to a reviewer that background use is disclosed.

**Optional 6:** Legal rights, or Sakhi chat.

## Rules

- [ ] **Use real app screens.** No mockups, no fabricated data — metadata must
      match the app (Guideline 2.3).
- [ ] **Realistic but non-identifying data.** Fictional contact names, no real
      phone numbers, no real home addresses on the map.
- [ ] **Never show an active emergency in progress** as the lead image.
- [ ] Status bar: full signal, full battery, a neutral time (9:41 is Apple's
      convention).
- [ ] Light mode for the primary set. A dark-mode variant is optional and only
      if it does not push the strong screens below the fold.
- [ ] Captions short — roughly six words. They are read at thumbnail size.
- [ ] **Do not imply automatic emergency-services contact.** The app alerts
      user-designated contacts; the 112 button is manual. Captions claiming
      otherwise contradict the app and invite scrutiny (`09-AppReview.md`).
- [ ] No pricing claims in screenshots — pricing changes, screenshots go stale.

## Capture procedure

1. Build a `preview` or `production` build.
2. Run on the **6.7" simulator** (iPhone 16 Pro Max) → `⌘S`.
3. Repeat on a **6.5" simulator** (iPhone 11 Pro Max).
4. Seed consistent demo data first — the same fictional contacts and the same
   map location across every shot. Inconsistent data across screenshots looks
   unfinished.
5. Verify exact pixel dimensions before upload; App Store Connect rejects
   mismatches.

## App preview video — optional, not recommended for v1.0.0

A 15–30s video can lift conversion, but for this app the obvious content is an
SOS demo, which is easy to film in a way that looks like a real emergency or
implies emergency-services dispatch. Skip it for the first release rather than
get the tone wrong.

## Status

**No screenshots have been captured.** This requires a built app and a
simulator, neither of which exists in this environment. This is a plan.
