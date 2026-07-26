#!/usr/bin/env bash
# Replaces the TypeScript copy bundled inside the globally-installed eas-cli
# with a version that still exposes the classic compiler API (ts.ModuleKind).
# eas-cli's bundled ts-node declares "typescript" as an unbounded optional
# peer dependency (>=2.7), so a plain `npm install -g eas-cli` can silently
# resolve it to whatever is newest on the registry — including a future
# major version whose package layout drops that API, which crashes eas-cli's
# app.config.ts loader with "Cannot read properties of undefined (reading
# 'CommonJS')". Not part of the app — safe to delete once eas-cli is fixed
# upstream.
set -euo pipefail

EAS_DIR="$(npm root -g)/eas-cli"
if [ ! -d "$EAS_DIR" ]; then
  echo "eas-cli not found under $(npm root -g) — is it installed globally?" >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

npm install typescript@5.9.2 --no-save --prefix "$TMP_DIR"
rm -rf "$EAS_DIR/node_modules/typescript"
cp -r "$TMP_DIR/node_modules/typescript" "$EAS_DIR/node_modules/typescript"

echo "Fixed. typescript version inside eas-cli is now:"
node -e "console.log(require('$EAS_DIR/node_modules/typescript').version)"
