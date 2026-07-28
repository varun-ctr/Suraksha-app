#!/usr/bin/env bash
# Retries just the iOS preview (simulator) build.
set -uo pipefail
cd "$(dirname "$0")/.."

eas build --profile preview --platform ios --non-interactive --no-wait
