#!/usr/bin/env sh
#
# Post-deployment verification for the Suraksha api-server.
#
# WHY THIS EXISTS
# ---------------
# `GET /ready` reports which integrations are configured, but it returns
# HTTP 200 with {"status":"ok"} *unconditionally* — even when Supabase or
# Firebase are entirely unconfigured (see src/routes/health.ts). That is a
# deliberate design choice with a real consequence: a mis-provisioned
# instance looks healthy to any probe that only checks the status code.
#
# This script is the operator-side gate that closes that gap without
# changing the endpoint's behaviour (which could break an autoscaler that
# currently depends on /ready always returning 200 — see
# docs/operations/08-Release-Process.md).
#
# It reads the integrations map and fails loudly when something required
# for production is missing.
#
# USAGE
#   sh scripts/verify-deployment.sh https://your-backend.example.com
#   sh scripts/verify-deployment.sh https://... --allow-degraded
#
#   --allow-degraded   Warn on missing OPTIONAL integrations instead of
#                      failing. Required integrations always fail.
#
# EXIT CODES
#   0  all required integrations present
#   1  a required integration is missing, or a health check failed
#   2  usage error / server unreachable
#
# This script makes no changes to anything. It only reads two public
# health endpoints.

set -eu

BASE_URL="${1:-}"
ALLOW_DEGRADED="${2:-}"

if [ -z "$BASE_URL" ]; then
  echo "usage: sh scripts/verify-deployment.sh <base-url> [--allow-degraded]" >&2
  exit 2
fi

BASE_URL="${BASE_URL%/}"

# Integrations without which the app is functionally broken in production.
#   firebase — every authenticated route 401s without it
#   supabase — no persistence; ALSO disables rate limiting and SOS
#              idempotency, both of which fail OPEN (see
#              docs/devops/10-Infrastructure-Security.md)
REQUIRED="firebase supabase"

# Integrations that gate exactly one feature and degrade to a clear 503.
OPTIONAL="twilio openai resend googlePlaces"

# Exported so the node parser below can read them from process.env.
export REQUIRED OPTIONAL ALLOW_DEGRADED

echo "==> Verifying deployment at ${BASE_URL}"
echo

# ---------------------------------------------------------------- liveness
echo "--> GET /healthz"
# curl already emits 000 for a connection failure via %{http_code}; do NOT add
# a `|| echo 000` fallback or the two concatenate into "000000".
set +e
HEALTH_CODE="$(curl -s -o /tmp/suraksha_health.json -w '%{http_code}' \
  --max-time 15 "${BASE_URL}/healthz" 2>/dev/null)"
set -e

if [ "$HEALTH_CODE" != "200" ]; then
  echo "    FAIL  expected HTTP 200, got ${HEALTH_CODE}" >&2
  echo
  echo "RESULT: FAIL — server is not reachable or not healthy." >&2
  exit 1
fi
echo "    OK    HTTP 200"

# --------------------------------------------------------------- readiness
echo "--> GET /ready"
set +e
READY_CODE="$(curl -s -o /tmp/suraksha_ready.json -w '%{http_code}' \
  --max-time 15 "${BASE_URL}/ready" 2>/dev/null)"
set -e

if [ "$READY_CODE" != "200" ]; then
  echo "    FAIL  expected HTTP 200, got ${READY_CODE}" >&2
  exit 1
fi
echo "    OK    HTTP 200"
echo

# Parse with node rather than jq — node is guaranteed present in this repo's
# toolchain, jq is not. `set +e` so a non-zero exit is captured rather than
# aborting the script before cleanup.
set +e
node --input-type=module -e '
import { readFileSync } from "node:fs";

const required = process.env.REQUIRED.split(" ").filter(Boolean);
const optional = process.env.OPTIONAL.split(" ").filter(Boolean);
const allowDegraded = process.env.ALLOW_DEGRADED === "--allow-degraded";

let body;
try {
  body = JSON.parse(readFileSync("/tmp/suraksha_ready.json", "utf8"));
} catch {
  console.error("FAIL  /ready did not return parseable JSON");
  process.exit(1);
}

const integrations = body.integrations ?? {};
const missingRequired = [];
const missingOptional = [];

console.log("Integration status:");
for (const name of [...required, ...optional]) {
  const configured = integrations[name] === true;
  const tag = required.includes(name) ? "required" : "optional";
  console.log(`  ${configured ? "OK   " : "MISS "} ${name} (${tag})`);
  if (!configured) {
    (required.includes(name) ? missingRequired : missingOptional).push(name);
  }
}

// Report anything the server knows about that this script does not, so a
// newly-added integration is surfaced rather than silently ignored.
const unknown = Object.keys(integrations).filter(
  (k) => !required.includes(k) && !optional.includes(k),
);
if (unknown.length) {
  console.log(`\nNote: /ready reports integrations this script does not classify: ${unknown.join(", ")}`);
  console.log("      Update REQUIRED/OPTIONAL in scripts/verify-deployment.sh.");
}

console.log("");

if (missingRequired.length) {
  console.error(`RESULT: FAIL — missing REQUIRED integrations: ${missingRequired.join(", ")}`);
  console.error("");
  console.error("Do not route production traffic to this instance.");
  if (missingRequired.includes("supabase")) {
    console.error("Note: without Supabase, rate limiting and SOS idempotency");
    console.error("      both fail OPEN — uncapped third-party spend and");
    console.error("      possible duplicate emergency SMS.");
  }
  process.exit(1);
}

if (missingOptional.length) {
  if (allowDegraded) {
    console.log(`RESULT: PASS (degraded) — missing optional: ${missingOptional.join(", ")}`);
    process.exit(0);
  }
  console.error(`RESULT: FAIL — missing optional integrations: ${missingOptional.join(", ")}`);
  console.error("Re-run with --allow-degraded to accept this deliberately.");
  process.exit(1);
}

console.log("RESULT: PASS — all integrations configured.");
'
VERIFY_STATUS=$?
set -e

rm -f /tmp/suraksha_health.json /tmp/suraksha_ready.json
exit "$VERIFY_STATUS"
