# 4. App Store Connect Checklist

Everything here is **console work**. None of it can be done from the repository.

## App record

- [ ] App created in App Store Connect with bundle ID `com.sakhisuraksha.app`
- [ ] Record the **Apple ID (numeric)** → `eas.json` `ascAppId`
- [ ] Record the **Team ID** → `eas.json` `appleTeamId`
- [ ] Primary language set
- [ ] **Primary category:** Health & Fitness *(recommended — confirm; see
      `01-Submission.md`)*
- [ ] Secondary category: Navigation or Utilities
- [ ] Copyright: `2026 <Legal Entity>`

## URLs

- [ ] **Privacy Policy URL** — mandatory. Must be publicly reachable. In-app
      policy exists (`app/privacy.tsx`) but Apple requires a hosted URL.
- [ ] **Support URL** — mandatory. `https://suraksha.in` is linked in-app;
      confirm it resolves and actually hosts support content.
- [ ] Marketing URL — optional

## Age rating

Answer the questionnaire honestly. For this app, the answers that matter:

- [ ] **Unrestricted web access** — the app opens external links (maps, `tel:`,
      WhatsApp) and has an AI chat. Answer accordingly.
- [ ] **User-generated content** — **Yes.** Community incident reports are
      user-submitted. Apple then requires content moderation, a mechanism to
      report objectionable content, and the ability to block abusive users
      (Guideline 1.2). **Confirm what the app actually provides before
      answering** — a moderation queue exists (`ModerationBadge`,
      `community_report_spam_signal`), but verify it satisfies 1.2 or consider
      whether community reports should ship in v1.0.0.
- [ ] Medical/treatment info — **No**. The app provides safety tooling and
      legal-rights information, not medical advice.
- [ ] Expected rating: 12+ or 17+ depending on the UGC answer

**This is the second-most-likely rejection area after background location.**
UGC obligations under 1.2 are frequently underestimated.

## Privacy Nutrition Labels

Must agree with the Privacy Manifest already in the build. Declare:

| Data type | Collected | Linked to user | Tracking | Purpose |
|---|---|---|---|---|
| Precise Location | Yes | Yes | No | App Functionality |
| Phone Number | Yes | Yes | No | App Functionality |
| Email Address | Yes | Yes | No | App Functionality |
| Photos | Yes | Yes | No | App Functionality |
| User ID | Yes | Yes | No | App Functionality |
| Crash Data | Yes | **No** | No | App Functionality |
| Contacts | See note | — | — | — |

**Contacts note:** the app uses the native contact *picker*
(`presentContactPickerAsync`), so it never reads the address book wholesale —
only the entries a user explicitly selects, which are then stored as trusted
contacts. Declare what is actually stored (name + number the user chose), not
"Contacts" access broadly. Getting this wrong in either direction is a problem:
over-declaring invites scrutiny, under-declaring is a compliance failure.

- [ ] **Tracking: No** across the board — the app does no cross-app tracking and
      correctly ships no ATT prompt
- [ ] Cross-check every row against `ios.privacyManifests` in `app.config.ts`

## Build

- [ ] `eas build --profile production --platform ios` succeeds
- [ ] Build appears in App Store Connect
- [ ] Export compliance **not prompted** (`usesNonExemptEncryption: false`)
- [ ] Build number incremented (`autoIncrement: true`)
- [ ] **Record the minimum iOS version from the build** — still unknown
      (`01-Submission.md`)

## Review information

- [ ] **Demo account** — non-negotiable. Most functionality is behind sign-in;
      reviewers reject builds they cannot enter.
      ```
      Email: demo@…      Password: …
      ```
- [ ] Contact name, phone, email
- [ ] **Review notes** — use the template in `08-LaunchChecklist.md`. Must cover:
  - Background location activates **only** during a user-initiated SOS or
    journey, never at launch, and stops when it ends
  - Where onboarding discloses this before any prompt
  - How to test SOS **without contacting anyone** (cancel during the 3-second
    countdown)
  - That the app alerts user-designated contacts and does **not** place
    automatic emergency-services calls

## Screenshots and metadata

- [ ] Per `05-Screenshots.md`
- [ ] Listing text per `06-StoreListing.md`
- [ ] "What's New" per `07-ReleaseNotes.md`
- [ ] Screenshots show the real, current app

## Pre-submission verification

- [ ] `docs/testflight/09-Regression-Gate.md` fully passed
- [ ] `02-TestFlight.md` executed on a physical device
- [ ] `03-Manual-Testing.md` on at least the minimum device pool
- [ ] **Premium screen: confirm the "coming soon" notice does not appear
      alongside purchase buttons** — regression check for this phase's P0 fix
- [ ] Confirm as a product decision whether Premium ships in v1.0.0 at all
- [ ] Sandbox purchase and restore verified
- [ ] Sentry receiving events tagged with the correct release and environment

## Submission

- [ ] Phased release **enabled** — with OTA inert and no prior build to
      re-promote, the rollout percentage is the only working blast-radius
      control (`docs/production/08-Rollback.md`)
- [ ] Manual release (not automatic on approval), so launch timing is chosen
- [ ] Submit
- [ ] Monitor per `08-LaunchChecklist.md`
