# 3. Real Device Validation Matrix

Device/OS coverage. Functional checklists are in `02-TestFlight.md`; this
document is the matrix and the condition-specific tests.

## Device matrix

| Device | Why it is in the matrix | Priority |
|---|---|---|
| **iPhone SE (2nd/3rd gen)** | Smallest supported viewport. The documented "'I'm Safe' may require scrolling with 5 contacts" finding (`docs/ux-audit/08-Emergency-UX.md`) is most acute here — and it affects the control that stops a false alarm. | **Highest** |
| **iPhone 13** | Mainstream baseline; notch | High |
| **iPhone 15** | Dynamic Island; current-generation baseline | High |
| iPad | **Out of scope** — `supportsTablet: false`, verified | — |

## OS matrix

| OS | Status |
|---|---|
| Latest iOS | Required |
| Previous major iOS | Required |
| **Minimum supported iOS** | ⚠️ **Unknown** — no `deploymentTarget` in config and no `ios/` directory. Determine via `npx expo prebuild --platform ios && grep "platform :ios" ios/Podfile`, then test that floor. |

**Minimum defensible pool if the full matrix is not achievable:** iPhone SE +
one current-generation iPhone, on latest and previous iOS. That covers the
smallest viewport and the newest hardware — the two ends where failures cluster.
Testing only current flagships is testing the easy case.

## Per-device checks (run all on every device)

| # | Check | Pass criterion |
|---|---|---|
| 1 | Cold start | Home renders < ~5s; no white screen |
| 2 | SOS reachable | Trigger visible without scrolling |
| 3 | SOS trigger → cancel | Returns to idle |
| 4 | **"I'm Safe" reachable with 5 contacts** | Reachable during an active SOS — **the SE-specific check** |
| 5 | Journey start → check-in | Works |
| 6 | Map renders | Tiles load, user dot present |
| 7 | Dark mode | Every screen legible; map re-skins |
| 8 | VoiceOver | SOS trigger, Cancel, "I'm Safe" all announce real names |
| 9 | Dynamic Type (largest) | Countdown number and button labels not clipped |
| 10 | Sign in with Apple | Native sheet completes |

## Condition matrix

### Dark Mode
- [ ] Every screen legible; no white boxes, no invisible text
- [ ] Map applies `DARK_MAP_STYLE`
- [ ] SOS countdown sheet high-contrast
- [ ] WhatsApp mini-button legible (recoloured in the UX phase for WCAG AA)

### Low battery
- [ ] Enable Low Power Mode → SOS still triggers and cancels
- [ ] Journey continues; note any OS throttling of background location
- [ ] 1-hour journey drain comparable to baseline
      (`docs/performance-audit/04-Battery.md`)

### Poor network
- [ ] Network Link Conditioner at 3G/high-latency
- [ ] SOS activates; "Saving emergency record…" persists then resolves
- [ ] Sakhi chat backoff engages, then shows the offline banner
- [ ] No subsystem hangs indefinitely

### No network / Airplane mode
- [ ] SOS triggers, counts down, cancels — **all local, must work**
- [ ] Manual Call/SMS/WhatsApp buttons available
- [ ] Journey timer continues (wall-clock, not network-dependent)
- [ ] Map degrades with a notice, not a blank screen
- [ ] Reconnect → queued record persists, **no duplicate**

### Background
- [ ] SOS active → background 5+ min → foreground: state consistent
- [ ] Journey overdue while backgrounded → local notification fires
- [ ] Background location continues during an active SOS
- [ ] Lock screen 30+ min during a journey → elapsed time accurate

### Killed app
- [ ] Force-quit during SOS → relaunch resumes (< 30 min) or reconciles as
      stale (> 30 min)
- [ ] Force-quit during journey → correct elapsed time on relaunch
- [ ] Force-quit → background tracking stops (expected iOS behaviour, not a bug
      — record what actually happens)
- [ ] Reboot mid-journey → relaunch recovers correctly

## Recording results

One row per device × check in the release ticket. A failure blocks release only
if it maps to a Launch Blocker (`docs/testflight/09-Regression-Gate.md`);
otherwise log it as a known issue.

## What cannot be validated here

Every item in this document requires a physical device. **No device, simulator,
or profiler exists in the environment this was written in** — nothing in this
matrix has been executed. It is a plan, not a result.
