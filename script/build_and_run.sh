#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DERIVED_DATA="$ROOT_DIR/.local/DerivedData"
APP_PATH="$DERIVED_DATA/Build/Products/Debug/Efude.app"

cd "$ROOT_DIR"
mkdir -p "$DERIVED_DATA"

if pgrep -x Efude >/dev/null 2>&1; then
  pkill -x Efude
fi

xcodebuild \
  -scheme Efude \
  -project Efude.xcodeproj \
  -configuration Debug \
  -derivedDataPath "$DERIVED_DATA" \
  build \
  CODE_SIGNING_ALLOWED=NO \
  ENABLE_USER_SCRIPT_SANDBOXING=NO

if [[ "${1:-}" == "--verify" ]]; then
  /usr/bin/open -n "$APP_PATH"
  sleep 2
  pgrep -x Efude >/dev/null
  echo "Efude is running."
else
  /usr/bin/open -n "$APP_PATH"
fi
