#!/usr/bin/env bash
# Ad-hoc diagnostic for the eas-cli / TypeScript config-loading crash.
# Not part of the app build — safe to delete once the issue is resolved.
set -uo pipefail
cd "$(dirname "$0")/.."

PROJECT_ID="${EXPO_PUBLIC_EAS_PROJECT_ID:-f99db77e-ea78-4ce9-a98d-a16dda15b312}"
OWNER="${EXPO_PUBLIC_EAS_OWNER:-varun0241}"

section() { echo; echo "### $1"; }

section "1. which eas"; which eas
section "2. eas --version"; eas --version
section "3. which node"; which node
section "4. node --version"; node --version
section "5. npm root -g"; npm root -g
section "6. every typescript copy under eas-cli's own node_modules tree"
EAS_DIR="$(npm root -g)/eas-cli"
find "$EAS_DIR/node_modules" -type d -name typescript -path '*/node_modules/typescript' 2>/dev/null | while read -r dir; do
  echo "$dir -> $(node -e "console.log(require('$dir').version)" 2>&1)"
done
section "7. npm ls typescript -g"; npm ls typescript -g
section "8. pnpm ls typescript"; pnpm ls typescript
section "9. npx expo config"
EXPO_PUBLIC_EAS_PROJECT_ID="$PROJECT_ID" EXPO_PUBLIC_EAS_OWNER="$OWNER" npx expo config
section "10. eas project:info"
EXPO_PUBLIC_EAS_PROJECT_ID="$PROJECT_ID" EXPO_PUBLIC_EAS_OWNER="$OWNER" eas project:info
# eas build:configure has no --non-interactive flag and can prompt for a
# platform choice, so it's deliberately not run automatically here — run it
# yourself with -p android|ios|all when you're ready.
