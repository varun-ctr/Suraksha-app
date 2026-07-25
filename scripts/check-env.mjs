#!/usr/bin/env node
/**
 * Pre-build environment validation for the Suraksha mobile app.
 *
 * WHY THIS EXISTS
 * ---------------
 * `core/config/config.ts` validates configuration at RUNTIME: missing required
 * vars render ConfigErrorScreen, and missing recommended vars log a warning
 * only when `__DEV__`. That is the right runtime behaviour for a safety app —
 * a hard crash would be worse than a clear message — but it means a
 * misconfigured PRODUCTION build ships, installs, launches, and only then
 * misbehaves. Worse, the two most consequential omissions are silent:
 *
 *   - No EXPO_PUBLIC_SENTRY_DSN  -> every telemetry module no-ops. The build
 *                                  is entirely unmonitored and nothing warns.
 *   - No EXPO_PUBLIC_BACKEND_URL -> apiClient skips every request. OTP sign-in,
 *                                  Sakhi chat and nearby-places are inert.
 *
 * This script moves that check EARLIER — before a build is produced — and makes
 * it stricter for production, where "degrades gracefully" is not good enough.
 *
 * It reads process.env only. It does not modify anything and does not print
 * any value, only variable names and whether they are set.
 *
 * USAGE
 *   node scripts/check-env.mjs [development|staging|production]
 *   node scripts/check-env.mjs production --env-file artifacts/suraksha/.env.production
 *
 * EXIT CODES
 *   0  all required variables present for the target environment
 *   1  something required is missing
 *   2  usage error
 */

import { readFileSync } from "node:fs";

// Mirrors core/config/config.ts REQUIRED_VARS. Keep in sync — a drift here is
// a false sense of safety, so 12-Production-Readiness.md records the coupling.
const REQUIRED_ALWAYS = [
  "EXPO_PUBLIC_SUPABASE_URL",
  "EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY",
  "EXPO_PUBLIC_FIREBASE_API_KEY",
  "EXPO_PUBLIC_FIREBASE_AUTH_DOMAIN",
  "EXPO_PUBLIC_FIREBASE_PROJECT_ID",
  "EXPO_PUBLIC_FIREBASE_STORAGE_BUCKET",
  "EXPO_PUBLIC_FIREBASE_MESSAGING_SENDER_ID",
  "EXPO_PUBLIC_FIREBASE_APP_ID",
];

// Runtime treats these as "recommended" (warn only). For a production build
// they are blocking: each covers a failure that is otherwise silent.
const REQUIRED_IN_PRODUCTION = [
  "EXPO_PUBLIC_SENTRY_DSN",
  "EXPO_PUBLIC_GOOGLE_MAPS_API_KEY",
  "EXPO_PUBLIC_REVENUECAT_IOS_API_KEY",
  "EXPO_PUBLIC_REVENUECAT_ANDROID_API_KEY",
  "EXPO_PUBLIC_BACKEND_URL",
  "EXPO_PUBLIC_EAS_PROJECT_ID",
  "EXPO_PUBLIC_ENVIRONMENT",
];

// Values that are syntactically present but semantically unset.
const PLACEHOLDERS = new Set([
  "YOUR_GOOGLE_MAPS_API_KEY",
  "TODO_EAS_PROJECT_ID",
  "TODO_APP_STORE_CONNECT_APP_ID",
  "TODO_APPLE_TEAM_ID",
  "https://example.com",
]);

const VALID_ENVS = new Set(["development", "staging", "production"]);

function parseArgs(argv) {
  const args = argv.slice(2);
  const env = args.find((a) => !a.startsWith("--")) ?? "development";
  const fileIdx = args.indexOf("--env-file");
  const envFile = fileIdx !== -1 ? args[fileIdx + 1] : undefined;
  return { env, envFile };
}

/** Minimal KEY=VALUE reader. Not a full dotenv parser — no interpolation. */
function loadEnvFile(path) {
  const out = {};
  let raw;
  try {
    raw = readFileSync(path, "utf8");
  } catch {
    console.error(`FAIL  could not read env file: ${path}`);
    process.exit(2);
  }
  for (const line of raw.split("\n")) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith("#")) continue;
    const eq = trimmed.indexOf("=");
    if (eq === -1) continue;
    const key = trimmed.slice(0, eq).trim();
    let value = trimmed.slice(eq + 1).trim();
    if (
      (value.startsWith('"') && value.endsWith('"')) ||
      (value.startsWith("'") && value.endsWith("'"))
    ) {
      value = value.slice(1, -1);
    }
    out[key] = value;
  }
  return out;
}

const { env, envFile } = parseArgs(process.argv);

if (!VALID_ENVS.has(env)) {
  console.error(`usage: node scripts/check-env.mjs [${[...VALID_ENVS].join("|")}] [--env-file <path>]`);
  process.exit(2);
}

const source = envFile ? { ...process.env, ...loadEnvFile(envFile) } : process.env;

const required =
  env === "production" ? [...REQUIRED_ALWAYS, ...REQUIRED_IN_PRODUCTION] : REQUIRED_ALWAYS;
const advisory = env === "production" ? [] : REQUIRED_IN_PRODUCTION;

console.log(`==> Checking environment: ${env}${envFile ? ` (from ${envFile})` : ""}\n`);

const missing = [];
const placeholder = [];
const warned = [];

for (const key of required) {
  const value = source[key]?.trim();
  if (!value) {
    missing.push(key);
    console.log(`  MISS  ${key}`);
  } else if (PLACEHOLDERS.has(value)) {
    placeholder.push(key);
    console.log(`  PLACE ${key}  (still a placeholder value)`);
  } else {
    console.log(`  OK    ${key}`);
  }
}

for (const key of advisory) {
  const value = source[key]?.trim();
  if (!value || PLACEHOLDERS.has(value)) {
    warned.push(key);
    console.log(`  warn  ${key}  (not required for ${env}, blocking in production)`);
  }
}

// Cross-check: EXPO_PUBLIC_ENVIRONMENT should agree with the target. A build
// labelled "development" that ships to production would file its crashes under
// the wrong Sentry environment and silently corrupt production alerting.
const declared = source.EXPO_PUBLIC_ENVIRONMENT?.trim();
if (declared && declared !== env) {
  console.log(`\n  MISMATCH  EXPO_PUBLIC_ENVIRONMENT is "${declared}" but checking "${env}".`);
  console.log("            Sentry events would be tagged with the wrong environment.");
  missing.push("EXPO_PUBLIC_ENVIRONMENT (mismatched)");
}

console.log("");

if (missing.length || placeholder.length) {
  if (missing.length) console.error(`RESULT: FAIL — missing: ${missing.join(", ")}`);
  if (placeholder.length) console.error(`RESULT: FAIL — placeholder values: ${placeholder.join(", ")}`);
  if (env === "production") {
    console.error("");
    console.error("Do not ship this build. Note in particular:");
    console.error("  - Without EXPO_PUBLIC_SENTRY_DSN the release is entirely unmonitored.");
    console.error("  - Without EXPO_PUBLIC_BACKEND_URL the app makes no backend calls at all.");
    console.error("  - Without a real EXPO_PUBLIC_EAS_PROJECT_ID, OTA rollback does not exist.");
  }
  process.exit(1);
}

if (warned.length) {
  console.log(`RESULT: PASS (${warned.length} production-only variable(s) unset — fine for ${env})`);
} else {
  console.log("RESULT: PASS — all checked variables present.");
}
process.exit(0);
