# 10. App Store Certification

## Scope and method

Evaluated as Apple would. Every finding is read from the repository or from
resolved Expo config — including `expo config --type introspect`, which applies
config-plugin mods and therefore shows what actually lands in `Info.plist`.
No physical device, simulator, Xcode, or App Store Connect access existed.

## Scores

| Metric | Score |
|---|---|
| App Store Readiness | **6/10** |
| TestFlight Readiness | **7/10** |
| Manual Testing Readiness | **5/10** |
| Subscription Readiness | **5/10** |
| Emergency Feature Readiness | **8.5/10** |
| Apple Guideline Compliance | **8/10** |
| **Overall App Store Readiness** | **6.5/10** |
| Estimated Submission Readiness | **~65%** |

**Guideline Compliance is 8** — the highest score here — because the things
Apple most often rejects are genuinely handled: Sign in with Apple present
(required alongside Google), in-app account deletion with verified server-side
purge, permission strings that name specific features, no unused permissions
(microphone correctly excluded), a Privacy Manifest, correct export-compliance
declaration, and a 1024×1024 icon with no alpha channel. Not 10, because
background location remains the highest-risk area and depends on review notes
that have not been written.

**Manual Testing is 5** — the checklists are complete and specific, but nothing
in them has been executed. No device exists here.

**Subscription is 5** — the code paths are traced and the Guideline 2.1
contradiction is fixed, but no sandbox purchase has ever been made, and whether
Premium should ship in v1.0.0 is an unmade product decision.

## P0 Issues

**1. Premium "coming soon" rendered above working purchase buttons.**
`app/premium.tsx` displayed *"Premium is not yet available"* unconditionally,
directly above purchase UI that appears whenever RevenueCat is configured — a
screen simultaneously selling Premium and stating it does not exist. Textbook
Guideline 2.1 rejection.
**✅ FIXED this phase** — gated behind `!available && !isPro`.

## P1 Issues

1. **Minimum iOS version unknown.** No `deploymentTarget`, no `ios/` directory
   (Expo CNG). Requires `expo prebuild` to determine. *Apple console/build task.*
2. **No demo account prepared.** Most functionality is behind sign-in;
   reviewers reject builds they cannot enter. *Console task.*
3. **Background-location review notes not written.** Config is correct and
   verified, but the reviewer must be told when and why "Always" is requested.
   The single most likely rejection path for this app. *Console task.*
4. **Premium ship/no-ship decision unmade.** The fix removes the
   contradiction; it does not answer whether Premium belongs in v1.0.0. If it
   does not, remove the entry point rather than labelling it. *Product decision.*
5. **Privacy Policy and Support URLs not confirmed reachable.** Both mandatory.
   `https://suraksha.in` is linked in-app but unverified. *Console task.*
6. **UGC obligations under Guideline 1.2.** Community reports are
   user-submitted, which triggers moderation, reporting, and blocking
   requirements. A moderation queue exists; whether it satisfies 1.2 needs
   confirming before answering the age-rating questionnaire. *Product + console.*

## P2 Issues

1. `app.json` is stale and shadowed by `app.config.ts` — confirmed empirically.
   A maintainer editing it would see no effect. Recommend deleting post-freeze.
2. Splash screen reuses the app icon rather than a purpose-designed asset.
   Cosmetic.
3. Privacy Nutrition Labels must be cross-checked against the Privacy Manifest —
   Apple compares them.
4. Store listing and screenshots not produced (drafts and plans provided).
5. App category, age rating, and copyright unset. *Console.*
6. Sandbox purchase and restore never validated on a device.

## P3 Issues

1. `icon.png` is 514 KB — larger than needed, no submission impact.
2. `community.comingSoon` is a dead translation key, rendered nowhere.
3. No App Preview video (deliberately not recommended for v1.0.0).
4. Store listing English-only — correct, since the sign-in screen is itself
   English-only in-app.

## Accepted Changes

**`app/premium.tsx` — gate the "coming soon" notice**

- **Classification:** Accepted — **Launch Blocker** (App Store rejection issue).
- **Reason:** Guideline 2.1 App Completeness. The screen contradicted itself.
- **Risk:** Low. One JSX conditional using state already destructured in the
  component. No logic, navigation, or new state.
- **Regression risk:** None. The notice still shows when purchases genuinely
  are unavailable; it correctly disappears when they are not.
- **Rollback:** Revert the conditional.
- **Expected benefit:** Removes the most concrete self-inflicted rejection
  cause in the build.

## Rejected Changes

| Proposal | Why |
|---|---|
| Delete stale `app.json` | Not a Launch Blocker. Removing config without a build to validate against is what freeze exists to defer. Recommended post-freeze. |
| Set `LSApplicationCategoryType` in config | Category is set in App Store Connect; adding it to Info.plist would be a second source of truth. |
| Remove the Premium entry point entirely | Requires a product decision this audit cannot make. The contradiction is fixed either way. |
| Design a dedicated splash asset | Cosmetic; not a Launch Blocker. |
| Set `ios.deploymentTarget` explicitly | Would be guessing. Read it off a real prebuild instead. |
| Localise the store listing | The app's own sign-in screen is English-only; localising the listing would over-promise. |
| Add an ATT prompt | The app does no tracking. Declaring it would be worse than omitting it. |

## Manual Tasks Remaining

1. Execute `02-TestFlight.md` on a physical device
2. Execute `03-Manual-Testing.md` across the device matrix
3. Sign in with Apple on real hardware
4. Sandbox purchase + restore
5. Capture screenshots (`05-Screenshots.md`)
6. 4-hour backgrounded journey soak test
7. First execution of the Maestro `safe` suite
8. Verify Sentry receives events tagged with the correct release/environment

## Apple Console Tasks Remaining

1. Create the App Store Connect record; record `ascAppId` and `appleTeamId`
2. Set category, age rating (**including the UGC question**), copyright
3. Add Privacy Policy and Support URLs
4. Complete Privacy Nutrition Labels; cross-check against the Privacy Manifest
5. Create the demo account and add review notes
6. Upload screenshots and listing copy
7. Register the App Store Connect API key for `eas submit`
8. Verify Distribution certificate and provisioning profile; record expiry
9. Enable phased release; choose manual release

## Certification decisions

### Internal TestFlight — **Yes, conditionally**

Certified once three mechanical items are done: `eas init`, a passing
`check-env.mjs production`, and confirmed Sentry ingestion from the real build.
Nothing about the app blocks internal distribution — the code has passed
thirteen certification phases and this phase found exactly one App Store issue,
now fixed.

**Condition:** internal testers must be told they are exercising **production
data** (no staging environment exists) and that a bad build cannot be rolled
back quickly (OTA inert).

### External TestFlight — **No, not yet**

Beta App Review is a real review. Four items must be closed first, all console
or product work, none requiring code:

1. Demo account
2. Background-location justification in review notes
3. Premium ship/no-ship decision
4. Privacy policy URL reachable

Submitting without #1 or #2 is the most predictable way to be rejected.

### App Store Submission — **No**

Everything in External TestFlight, plus:

5. Minimum iOS version determined from a real build
6. Age rating answered, with the UGC/Guideline 1.2 position confirmed
7. Privacy Nutrition Labels completed and cross-checked
8. Screenshots and listing finalised, with safety-claim discipline reviewed
9. Sandbox purchase and restore verified on hardware
10. Device matrix executed

Plus the two infrastructure blockers carried from
`docs/production/12-Production-Readiness.md` — no staging environment and no
demonstrated rollback. Neither blocks TestFlight; both make a public launch
riskier than it needs to be for an app people rely on in emergencies.

**None of the ten is an application defect.** The build itself is in good shape;
what remains is console configuration, product decisions, and validation that
requires hardware.

## Verification performed for this pass

`npx tsc -p tsconfig.json --noEmit`: 0 errors. `pnpm --filter
@workspace/suraksha run lint`: 0 errors (9 pre-existing warnings, unchanged).
`pnpm run test`: 100/100 passing. `npx madge --circular`: clean.
`npx expo export --platform web`: builds clean.

Config verified via `expo config --type public` (confirming `app.json` is
shadowed) and `--type introspect` (confirming `UIBackgroundModes`, every
`NS*UsageDescription`, the absent microphone key, and
`ITSAppUsesNonExemptEncryption`). Icon verified by reading the PNG header
directly: 1024×1024, color type 2, no alpha.

**No build was produced and no device was used.** Everything requiring either
remains unverified and is listed above as such.
