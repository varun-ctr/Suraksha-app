# 6. Production Build Verification

**No production build has been produced.** `eas build` requires an
authenticated Expo account; this environment has none (`eas whoami` →
"Not logged in", checked this session). Everything below is either a static
check that was actually run, with its real result, or explicitly marked as
requiring a real build/device.

## Static verification actually performed this session

| Check | Command | Result |
|---|---|---|
| Clean install | `pnpm install --frozen-lockfile` | ✅ Pass |
| Typecheck | `pnpm run typecheck` | ✅ 0 errors |
| Prebuild — Android | `expo prebuild --platform android --no-install` | ✅ Succeeds |
| Prebuild — iOS | `expo prebuild --platform ios --no-install` | ✅ Succeeds |
| Gradle/native Android build | `./gradlew :app:properties` | ❌ **Cannot run** — no `ANDROID_HOME`, and the required JDK 17 toolchain cannot be fetched (proxy returns 403 to the toolchain resolver). This is an environment limitation, not a repository defect. |
| Xcode/CocoaPods build | `pod install` / `xcodebuild` | ❌ **Not attempted** — no macOS/Xcode toolchain exists in this Linux container; iOS native compilation is categorically impossible here regardless of network access |
| Web export (proxy for "does the JS bundle build") | `expo export --platform web` | ✅ Builds clean (confirmed in the prior sprint) |

## Why "prebuild succeeds" is meaningful but not sufficient

`expo prebuild` proves the **config-to-native-project generation step**
works: every plugin resolves, every Info.plist/AndroidManifest mod applies
without error, and the resulting native project is structurally valid. It
does **not** compile a single line of native (Objective-C/Swift/Kotlin/Java)
code, does not run Gradle, does not invoke Xcode, and cannot catch a native
build-time error (a missing native dependency, an incompatible native SDK
version, a Podfile resolution conflict). Those are only caught by an actual
`eas build`, which happens on Expo's build servers, not here.

## What this means concretely for readiness

| Layer | Verified here | Verified only by a real EAS build |
|---|---|---|
| JS/TS correctness | ✅ typecheck, lint, tests, madge | — |
| Config → native project generation | ✅ prebuild succeeds both platforms | — |
| Native dependency resolution (CocoaPods, Gradle) | ❌ cannot run in this environment | Required |
| Native compilation | ❌ cannot run in this environment | Required |
| Code signing | ❌ no credentials in this environment | Required |
| App launches on a device/simulator | ❌ no device available | Required |

## Honest bottom line

Every check that **can** run without an EAS account, a macOS toolchain, or a
physical device has been run, and passed. The remaining verification —
whether the native build actually compiles and an installed binary actually
launches — has a hard, structural dependency on `eas build`, which this
environment cannot execute. This is not being deferred out of caution; it is
not physically possible to do from here.

## Release Freeze classification

No code changed to produce these results — all are read-only verifications.
