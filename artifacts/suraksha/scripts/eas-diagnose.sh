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
section "6. typescript version inside eas-cli"
node -e "console.log(require('$(npm root -g)/eas-cli/node_modules/typescript').version)"
section "7. npm ls typescript -g"; npm ls typescript -g
section "8. pnpm ls typescript"; pnpm ls typescript
section "9. npx expo config"
EXPO_PUBLIC_EAS_PROJECT_ID="$PROJECT_ID" EXPO_PUBLIC_EAS_OWNER="$OWNER" npx expo config
section "10. eas project:info"
EXPO_PUBLIC_EAS_PROJECT_ID="$PROJECT_ID" EXPO_PUBLIC_EAS_OWNER="$OWNER" eas project:info
section "11. eas build:configure"
EXPO_PUBLIC_EAS_PROJECT_ID="$PROJECT_ID" EXPO_PUBLIC_EAS_OWNER="$OWNER" eas build:configure --non-interactive
