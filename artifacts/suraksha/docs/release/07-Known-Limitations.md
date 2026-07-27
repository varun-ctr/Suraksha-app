# 7. Known Limitations

Every limitation here is either an environment constraint (this sandbox) or
a platform-console dependency (Expo/Apple/Google) — none is an application
defect.

## This execution environment, specifically

| Limitation | Evidence | Impact |
|---|---|---|
| No Expo account | `eas whoami` → "Not logged in" | `eas init`, `eas build`, `eas update`, `eas submit` cannot run |
| No Android SDK | `$ANDROID_HOME` unset | No local Gradle build possible |
| No JDK 17 toolchain, and it cannot be fetched | `./gradlew :app:properties` → `Cannot find a Java installation... Unable to tunnel through proxy (403)` | Confirms the above is not fixable by installing something locally — outbound fetch is blocked at the proxy level |
| No macOS/Xcode | Linux container | iOS native compilation is categorically impossible here, independent of any network or account issue |
| No physical device | Sandboxed cloud container | Zero real-device validation possible from this environment, for either platform |
| No production secrets | `check-env.mjs production` fails with 15 missing vars | Expected — this is not the Replit dev environment or any real deployment target |

## Platform-console dependencies (not environment-specific — true regardless of who runs this)

| Item | Why it can't be resolved without console access |
|---|---|
| `easProjectId`, `ascAppId`, `appleTeamId` | Assigned by Expo/Apple when a real project/app record is created — cannot be invented |
| iOS Distribution certificate, provisioning profile | Apple-issued, tied to a real Team ID |
| `google-play-service-account.json` | Generated in Google Play Console → API access, scoped to a real app listing |
| APNs `.p8` key | Apple Developer → Keys, requires a paid Apple Developer account |
| Firebase staging project | Requires creating a second real Firebase project |
| Real SMS/WhatsApp delivery | Requires a live Twilio/WhatsApp Business account sending to a real phone |

## What was still possible despite all of the above, and was done

- A real `expo prebuild` for both platforms, which resolved the previously
  "unknown" iOS minimum deployment target (**15.1**) and produced the
  complete (not just JS-config-level) Android permission list — see
  `01-EAS-Setup.md` and `02-Build-Checklist.md`.
- Full static verification: typecheck, lockfile integrity, config placeholder
  detection, environment-variable validation tooling exercised against its
  real failure mode.

## What remains genuinely unknown until a real build exists

- Whether the native build actually **compiles** (Gradle/Xcode-level
  correctness — CocoaPods dependency resolution, native SDK compatibility).
- App launch behavior on real hardware.
- Real push notification delivery (Expo push token → FCM/APNs round trip).
- Real Google Maps rendering (requires a non-placeholder, restricted API key).
- Real RevenueCat sandbox purchase flow.
- Real Sentry event ingestion tagged by release.

None of these can be shortened further from this environment. They are listed
here, not re-litigated as if they might be solvable with more static analysis
— they require a real build and a real device, full stop.
