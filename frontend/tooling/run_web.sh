#!/usr/bin/env bash
set -euo pipefail

FRONTEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -n "${FLUTTER_BIN:-}" ]]; then
  FLUTTER_CMD="$FLUTTER_BIN"
elif command -v flutter >/dev/null 2>&1; then
  FLUTTER_CMD="$(command -v flutter)"
elif [[ -x /tmp/flutter/bin/flutter ]]; then
  FLUTTER_CMD="/tmp/flutter/bin/flutter"
else
  echo "Flutter was not found. Set FLUTTER_BIN or add Flutter to PATH." >&2
  exit 1
fi

INDEX_BACKUP="$(mktemp)"
cp "$FRONTEND_DIR/web/index.html" "$INDEX_BACKUP"
restore_index() { cp "$INDEX_BACKUP" "$FRONTEND_DIR/web/index.html"; rm -f "$INDEX_BACKUP"; }
trap restore_index EXIT
python3 "$FRONTEND_DIR/tooling/configure_web.py"

API_BASE_URL="${API_BASE_URL:-http://localhost:8000}"
WEB_PORT="${WEB_PORT:-8080}"
DEFINES=("--dart-define=API_BASE_URL=$API_BASE_URL")
for key in GOOGLE_MAPS_API_KEY GOOGLE_OAUTH_CLIENT_ID FIREBASE_API_KEY FIREBASE_APP_ID FIREBASE_MESSAGING_SENDER_ID FIREBASE_PROJECT_ID FIREBASE_AUTH_DOMAIN FIREBASE_STORAGE_BUCKET FIREBASE_MEASUREMENT_ID FIREBASE_VAPID_KEY; do
  if [[ -n "${!key:-}" ]]; then DEFINES+=("--dart-define=$key=${!key}"); fi
done

cd "$FRONTEND_DIR"
"$FLUTTER_CMD" run -d chrome --web-port "$WEB_PORT" "${DEFINES[@]}"
