# 9. App Review — Compliance & Rejection Risk

Evaluated as a reviewer would. Every finding cites what was actually read or
resolved, not what is typical.

## Info.plist — verified by introspection, not assumption

`expo config --type introspect` runs config-plugin mods, so this is what
actually lands in `Info.plist`:

| Key | Value | Assessment |
|---|---|---|
| `UIBackgroundModes` | `["location","fetch"]` | ✅ **Correct** — background location will function |
| `NSLocationWhenInUseUsageDescription` | Present, specific | ✅ |
| `NSLocationAlwaysAndWhenInUseUsageDescription` | Present, specific | ✅ |
| `NSLocationAlwaysUsageDescription` | Present (legacy) | ✅ |
| `NSCameraUsageDescription` | Present | ✅ |
| `NSPhotoLibraryUsageDescription` | Present | ✅ |
| `NSContactsUsageDescription` | Present | ✅ |
| `NSFaceIDUsageDescription` | Present | ✅ |
| `NSMicrophoneUsageDescription` | **Absent** | ✅ **Correct and deliberate** — `microphonePermission: false` |
| `ITSAppUsesNonExemptEncryption` | `false` | ✅ |

**The absent microphone string is a positive finding.** `expo-image-picker`
declares a microphone permission by default; this config explicitly disables it.
Shipping an unused permission invites a reviewer to ask why you need it — a
common, avoidable rejection.

**Bluetooth:** not requested, no key present, no dependency. Correct.

**Tracking (`NSUserTrackingUsageDescription` / ATT):** absent, and correctly so.
The app does no cross-app tracking; Sentry runs with `sendDefaultPii: false` and
PII scrubbing. Declaring ATT without tracking would be worse than omitting it.

## Privacy Manifest — present

`ios.privacyManifests` declares collected data types (precise location, phone,
email, photos, user ID, crash data — all marked non-linked/non-tracking) and
Required-Reason API categories (UserDefaults, FileTimestamp, SystemBootTime,
DiskSpace). Generated into `PrivacyInfo.xcprivacy` at build time by Expo.

**Cross-check required before submission:** the Privacy Manifest and the App
Store Connect **Privacy Nutrition Labels** must agree. They are separate
declarations and Apple compares them. The nutrition labels are console-only —
see the mapping in `04-AppStore-Checklist.md`.

## Guideline-by-guideline

### 4.8 — Sign in with Apple: ✅ Compliant

The app offers Google Sign In, which triggers the requirement to also offer Sign
in with Apple. `usesAppleSignIn: true` and `expo-apple-authentication` are
present, and the implementation uses a SHA-256-hashed nonce with server-side
verification. **Requirement met.**

### 5.1.1(v) — Account deletion: ✅ Compliant

In-app account deletion exists, is reachable from Profile, and requires typing
"DELETE" to confirm. The backend authoritatively purges `emergency_contacts`,
`sos_events`, `journeys`, and `live_sessions` (verified in
`api-server/src/routes/auth.ts`) before the client removes the Firebase user.
**Requirement met** — this is a frequent rejection cause and it is genuinely
handled.

### 5.1.1 / 5.1.2 — Data collection and permissions: ✅ Low risk

Every purpose string names the specific feature it enables rather than
gesturing at "app functionality." Permissions are requested at point of use, not
at launch.

### 2.5.4 / 5.1.5 — Background location: ⚠️ **Highest rejection risk**

This is where a safety app is most likely to be rejected, and it needs active
management rather than a correct config alone.

**In the app's favour, all verified:**
- `UIBackgroundModes: ["location"]` present and justified
- "Always" permission requested **only** when an SOS or journey starts — never
  at launch (`core/permissions/backgroundLocation.ts`)
- Purpose string states the constraint plainly: *"only while an SOS is active"*
- Onboarding discloses background use **before** any prompt — corrected in the
  UX phase, where the copy previously claimed location was "never tracked in
  background," which was false

**What the reviewer must be told** (review notes, `04-AppStore-Checklist.md`):
that background location activates only during a user-initiated SOS or journey,
that it stops when the emergency ends, and where in onboarding this is disclosed.
Omitting this is the single most likely path to rejection.

### 2.1 — App Completeness: ⚠️ **One P0 found and fixed this phase**

`app/premium.tsx` rendered *"Premium is not yet available. These features are
planned for a future update."* **unconditionally** — directly above purchase
buttons that appear whenever RevenueCat is configured. A reviewer would see a
screen simultaneously offering to sell Premium and stating Premium does not
exist.

Apple rejects "coming soon" and placeholder copy under 2.1, and rejects it
harder when it sits next to purchasable content.

**Fixed:** the notice is now gated behind `!available && !isPro`, so it appears
only when purchases genuinely are not configured — which is the only situation
where it is true. When RevenueCat is configured, the screen sells Premium
without contradicting itself.

**Product decision still outstanding, and not one this audit can make:** whether
Premium should ship at all in v1.0.0. If it should not, the correct action is to
remove the entry point, not to label it "coming soon." Confirm before submitting.

Also verified: `community.comingSoon` exists as a translation key but is
**rendered nowhere** — a dead string, no submission impact.

### 3.1.1 — In-App Purchase: ✅ Compliant

Digital subscriptions go through RevenueCat → StoreKit. "Restore Purchases" is
present (required). Auto-renewal and cancellation disclosure copy exists
(`premium.note`). No external payment path.

### 4.2 — Minimum Functionality: ✅ Not a concern

SOS, journey tracking, maps, incident reporting, legal-rights content, and an
AI assistant. Substantial.

### 1.4.x / 5.x — Safety claims: ⚠️ Manage the wording

Apple scrutinises apps implying emergency-services capability. This app alerts
**user-designated contacts** and offers a manual "Call 112" button — it does not
place automatic emergency calls, which is the safer posture.

**Keep store copy consistent with that.** Do not imply the app contacts police
or emergency services automatically. `06-StoreListing.md` is written to this
constraint.

### 2.3.x — Accurate metadata

Screenshots must show the real app; the "coming soon" fix above matters here
too, since metadata and app content must agree.

## Rejection-risk summary

| # | Risk | Severity | Status |
|---|---|---|---|
| 1 | Background location justification | **High** | Config correct; **review notes mandatory** |
| 2 | Premium "coming soon" beside purchases | **Was P0** | ✅ **Fixed this phase** |
| 3 | Missing demo account | **High** | Console task — most functionality is behind sign-in |
| 4 | Privacy labels vs. Privacy Manifest mismatch | Medium | Console task; cross-check required |
| 5 | Minimum OS version unknown | Medium | Requires a real prebuild |
| 6 | Safety-claim overreach in store copy | Medium | Controlled by `06-StoreListing.md` |
| 7 | Missing privacy-policy / support URLs | Medium | Console task |
| 8 | Unused permissions | — | ✅ None — microphone correctly excluded |
| 9 | Icon alpha channel | — | ✅ Verified absent |
| 10 | Sign in with Apple | — | ✅ Present |
| 11 | Account deletion | — | ✅ Present and verified server-side |

## Release Freeze classification

**Change:** `app/premium.tsx` — gate the coming-soon notice on `!available && !isPro`.

- **Classification:** Accepted — **Launch Blocker** (App Store rejection issue,
  an explicit bypass criterion).
- **Reason:** Guideline 2.1. The screen contradicted itself and displayed
  "not yet available" above working purchase buttons.
- **Risk:** Low. One JSX conditional using state already destructured in the
  component. No logic, no navigation, no new state.
- **Regression risk:** None. When purchases are unavailable the notice still
  shows; when they are available it correctly does not.
- **Rollback:** Revert the conditional.
- **Expected benefit:** Removes the most concrete, self-inflicted rejection
  cause in the build.
