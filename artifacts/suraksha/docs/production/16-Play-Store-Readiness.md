# 16. Google Play Store Readiness

**This assessment did not exist before this phase.** Every prior certification
pass audited iOS App Store readiness (`docs/appstore/`, 10 files) in detail;
none evaluated the Android/Play Store side. That is a genuine, verifiable gap
— confirmed by a repository-wide search for "Play Console" turning up zero
dedicated audit documents — not an invented problem.

**Evidence classification** (same discipline as every other certification
document): ✅ Verified from repository · ⚠️ Requires Play Console access ·
📱 Requires a real device or a real build.

---

## 1. Package identity

| Item | Value | Status |
|---|---|---|
| Package name | `com.sakhisuraksha.app` (`app.config.ts`) | ✅ Set, matches iOS `bundleIdentifier` |
| `versionCode` | `1` | ✅ Set — **static**, no `autoIncrement` configured for Android in any `eas.json` build profile (only `production.autoIncrement: true` is declared, and EAS's autoIncrement covers both platforms when set — verify at build time `[⚠]`) |
| `adaptiveIcon` | foreground + `#7C3AED` background | ✅ Present |
| `allowBackup` | `false` | ✅ Explicit — correct for an app holding location history and emergency contacts; prevents Android Auto Backup from copying app data off-device |

## 2. Signing

Nothing about Android signing exists in the repository — **correct**, the
same posture as iOS. EAS manages the upload key remotely.

- [ ] ⚠️ Confirm **Google Play App Signing** is enrolled (recommended default
      for all new apps; Google holds the app signing key, EAS holds only the
      upload key) — reduces the blast radius of a lost EAS credential to "must
      re-key the upload cert," not "must publish under a new package name."
- [ ] ⚠️ `google-play-service-account.json` supplied at build/submit time
      (`eas.json` references the path; file correctly absent from the repo —
      see `15-Configuration-Matrix.md`)

## 3. Permissions — Play Console Data Safety implications

Verified from `app.config.ts` `android.permissions`:

| Permission | Justification (from code) | Play Console flag |
|---|---|---|
| `CAMERA` | Incident report photo, avatar capture | Standard — declare in Data Safety |
| `READ_CONTACTS` | Trusted contact selection | Standard — declare, **do not** claim contacts are shared with third parties (they are not — verified: contacts stay device-local except phone numbers a user explicitly adds as trusted contacts, which sync to Supabase under RLS) |
| `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` | SOS, journey, nearby-places map | Standard, but background variant below needs its own form |
| `POST_NOTIFICATIONS` | Local + push notifications | Standard |
| `READ_EXTERNAL_STORAGE` / `WRITE_EXTERNAL_STORAGE` | **Flagged, not fixed — target API unverified** | Under Expo's CNG model there is no `android/build.gradle` in this repository to read `targetSdkVersion` from directly, so the exact value cannot be confirmed without a real prebuild `[⚠]`. If the target API is 33+ (Expo SDK 54's default track), these two permissions are no-ops under scoped storage and only invite a Play Console permission-justification question with no code that needs the answer. **Recommendation, deferred**: confirm the target API via `expo prebuild --platform android` output, then remove both if confirmed unnecessary. Not done here — Release Freeze treats permission-manifest changes as rejected-by-default unless a Launch Blocker, and this is not one: nothing currently fails because these are present. |

**Background location** (`ACCESS_BACKGROUND_LOCATION`, injected by the
`expo-location` plugin via `isAndroidBackgroundLocationEnabled: true`, not
hand-declared — confirmed in `app.config.ts`): Google Play requires a
**separate declaration form** (distinct from Apple's review-notes approach)
justifying background location before a release using it can go out to
production. This is **Condition 11**'s Android-side twin and was not
previously scoped as an Android-specific task anywhere in this repository.

- [ ] ⚠️ Complete the Play Console **Background Location permission
      declaration form**, citing the same justification already written for
      Apple: live location continues reaching trusted contacts during an
      active SOS if the screen locks or the user switches apps.

## 4. Data Safety section

Google's Data Safety form asks for materially the same declarations as
Apple's Privacy Manifest, which this app already has fully specified
(`app.config.ts` → `ios.privacyManifests`, verified via
`expo config --type introspect`). Mapping that existing, verified source onto
Play's categories:

| Data type | Collected | Shared | Purpose |
|---|---|---|---|
| Precise location | Yes | With trusted contacts only, user-initiated (SOS/journey), not with Google/third parties | App functionality |
| Phone numbers | Yes | Trusted-contact numbers, stored under RLS | App functionality |
| Email address | Yes | Account identifier only | App functionality, account management |
| Photos/videos | Yes | Incident report attachments | App functionality |
| User-generated content | Yes | Community reports | App functionality |
| User IDs | Yes | Firebase UID | App functionality |
| Crash logs | Yes, **not linked to identity** (Sentry never receives `setUser`/`setTag` with an identifying value — verified in `core/analytics/crashReporting.ts`) | With Sentry (processor) | Analytics |

- [ ] ⚠️ Transcribe the table above into the Play Console Data Safety form —
      this is a form-filling task requiring console access, not a code or
      documentation gap; the underlying facts are already verified.
- [ ] ⚠️ Confirm whether encryption-in-transit and account-deletion-request
      checkboxes are answered consistently with the already-verified
      Firebase/Supabase server-side account deletion (`docs/auth-audit/`).

## 5. Content rating

- [ ] ⚠️ Complete the Play Console content rating questionnaire (IARC). No
      evidence in the repository predicts a rating — this app has no violent,
      sexual, or gambling content, but community-reports is user-generated
      content and Guideline-1.2-style UGC moderation questions apply equally
      here (see `docs/appstore/09-AppReview.md` for the Apple-side version of
      this same question; the answer should be identical on both forms).

## 6. Release tracks

`eas.json` → `submit.production.android.track: "internal"` — ✅ **correct
starting point.** Play Console's track ladder (Internal testing → Closed
testing → Open testing → Production) is stricter than TestFlight's
Internal/External split.

- [ ] ⚠️ No Closed or Open testing track has been configured in Play Console
      — expected at this stage, staged the same way `docs/final-certification/
      04-Go-NoGo.md` stages iOS distribution (Internal approved now, wider
      release on conditions).
- [ ] ⚠️ **Play Console's pre-launch report** (automated device-compatibility
      + crash scan on real device farm hardware) is Android's closest
      equivalent to the physical-device gap recorded throughout this
      certification (`docs/final-certification/07-Final-Certification.md`,
      "Never ran on a physical device"). Uploading the first internal-track
      build triggers it automatically — this is the cheapest available
      device-matrix signal for Android and does not require owning a physical
      device.

## 7. What this document did NOT find

No Android-specific code defect. Every item above is either a console-only
task or a deferred, non-blocking permission cleanup. **This assessment adds
zero new Launch Blockers** — it adds Play Console tasks that parallel
existing App Store conditions 9–11, tracked below.

## Findings summary

| # | Finding | Class | Severity |
|---|---|---|---|
| 1 | No Play Console record exists | Requires console | Parallel to Condition 9 (App Store Connect record) |
| 2 | Background location declaration form not filed | Requires console | Parallel to Condition 11 |
| 3 | Data Safety form not filed (facts already verified above) | Requires console | Parallel to Condition 10/11 |
| 4 | Content rating not completed | Requires console | New, Android-only |
| 5 | `google-services.json` absent, unenforced by tooling | Requires console + minor tooling gap | P2 — see `15-Configuration-Matrix.md` |
| 6 | `READ_EXTERNAL_STORAGE`/`WRITE_EXTERNAL_STORAGE` unnecessary on modern target API | Technical debt | P3 — deferred, non-blocking |
| 7 | Google Play App Signing enrollment unconfirmed | Requires console | P2 |

None of these are Launch Blockers as defined in
`docs/release-freeze/CHANGELOG.md` — none causes a crash, authentication
failure, SOS failure, journey failure, background-tracking failure,
notification failure, data loss, a P0/P1 security vulnerability, payment
failure, or backend outage. They are exactly what Conditions 9–11 already
describe, on the other store.
