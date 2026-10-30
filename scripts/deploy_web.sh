#!/usr/bin/env bash
# Build Flutter web + copiar privacidad + deploy a Firebase Hosting.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "→ flutter build web --release"
flutter build web --release

echo "→ copiar hosting/privacidad y brand → build/web"
rm -rf build/web/privacidad build/web/brand
mkdir -p build/web/privacidad build/web/brand
cp -R hosting/privacidad/. build/web/privacidad/
cp -R hosting/brand/. build/web/brand/

echo "→ firebase deploy --only hosting"
firebase deploy --only hosting --project cci-event

echo ""
echo "App:        https://cci-event.web.app"
echo "Privacidad: https://cci-event.web.app/privacidad"
