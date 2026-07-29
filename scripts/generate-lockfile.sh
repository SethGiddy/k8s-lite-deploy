#!/usr/bin/env bash
# Generates app/package-lock.json (requires network access to the npm
# registry). Run this locally, commit the resulting lockfile, then
# uncomment the `cache:` lines in .github/workflows/ci-cd.yaml and switch
# the install step to `npm ci` for faster, reproducible CI runs.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT_DIR}/app"

echo "==> Generating package-lock.json"
npm install --package-lock-only

echo "==> Verifying it resolves cleanly with npm ci"
npm ci --dry-run

echo
echo "Done. Next steps:"
echo "  1. git add app/package-lock.json"
echo "  2. git commit -m 'chore: add npm lockfile for reproducible installs'"
echo "  3. In .github/workflows/ci-cd.yaml, uncomment 'cache: npm' and"
echo "     'cache-dependency-path: app/package-lock.json', and change"
echo "     'npm install' to 'npm ci' in the Install dependencies step."
