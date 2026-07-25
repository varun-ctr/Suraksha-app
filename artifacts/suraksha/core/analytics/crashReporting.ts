/**
 * Crash/error reporting, wired to `components/ErrorBoundary.tsx`'s `onError`
 * prop (previously never passed, so caught render errors showed the user a
 * fallback screen and were otherwise invisible in production).
 *
 * No-ops entirely — including skipping `Sentry.init` — when
 * `EXPO_PUBLIC_SENTRY_DSN` isn't set, so this has zero effect until a real
 * DSN is added via Replit Secrets. Wrapped in try/catch throughout: a
 * problem reporting a crash must never itself crash the app.
 *
 * `beforeSend` runs every outgoing event through scrubSentryEvent() (see
 * sentryScrubber.ts) before it leaves the device — defense-in-depth on top
 * of this app's telemetry payloads already being PII-free by construction.
 */
import Constants from "expo-constants";
import * as Sentry from "@sentry/react-native";

import { scrubSentryEvent } from "@/core/analytics/sentryScrubber";

const dsn = process.env.EXPO_PUBLIC_SENTRY_DSN;

/**
 * Which deployment this build talks to. Set per EAS build profile
 * (see docs/production/01-Environment-Setup.md). Falls back to __DEV__ rather
 * than assuming "production", so an unlabelled local build can never pollute
 * production alerting — the failure mode is a mislabelled dev event, not a
 * missed production one.
 */
function resolveEnvironment(): string {
  const explicit = process.env.EXPO_PUBLIC_ENVIRONMENT?.trim();
  if (explicit) return explicit;
  return __DEV__ ? "development" : "production";
}

/**
 * Sentry release identifier. Without this, every crash from every version
 * lands in one undifferentiated bucket and "did the last release cause this?"
 * — the first question asked in any incident — is unanswerable.
 *
 * Format matches Sentry's convention: <bundle-id>@<version>+<build>.
 * `dist` is reported separately so two builds of the same marketing version
 * stay distinguishable.
 */
function resolveRelease(): { release?: string; dist?: string } {
  const cfg = Constants.expoConfig;
  const version = cfg?.version?.trim();
  if (!version) return {};

  const bundleId = cfg?.ios?.bundleIdentifier ?? cfg?.android?.package ?? "com.sakhisuraksha.app";
  const build = cfg?.ios?.buildNumber ?? (cfg?.android?.versionCode != null ? String(cfg.android.versionCode) : undefined);

  return {
    release: build ? `${bundleId}@${version}+${build}` : `${bundleId}@${version}`,
    dist: build,
  };
}

export function initCrashReporting(): void {
  if (!dsn) return;
  try {
    const { release, dist } = resolveRelease();
    Sentry.init({
      dsn,
      environment: resolveEnvironment(),
      ...(release ? { release } : {}),
      ...(dist ? { dist } : {}),
      tracesSampleRate: 0,
      sendDefaultPii: false,
      beforeSend: (event) => scrubSentryEvent(event as unknown as Record<string, unknown>) as never,
      beforeBreadcrumb: (breadcrumb) => scrubSentryEvent(breadcrumb as unknown as Record<string, unknown>) as never,
    });
  } catch {
    // Reporting is best-effort — never let a bad DSN/init failure crash startup.
  }
}

/** Reports a caught error (e.g. from ErrorBoundary.componentDidCatch). */
export function reportError(error: Error, componentStack?: string): void {
  if (!dsn) return;
  try {
    Sentry.captureException(error, componentStack ? { extra: { componentStack } } : undefined);
  } catch {
    // ignore — see file header
  }
}
