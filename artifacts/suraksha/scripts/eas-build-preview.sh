#!/usr/bin/env bash
# Starts EAS "preview" builds for Android and iOS (simulator) and prints the
# real build URLs/status EAS returns. Not part of the app — just a
# mobile-typing-friendly wrapper around `eas build`.
set -uo pipefail
cd "$(dirname "$0")/.."

echo "### Android preview build"
eas build --profile preview --platform android --non-interactive --no-wait

echo
echo "### iOS preview build (simulator)"
eas build --profile preview --platform ios --non-interactive --no-wait
