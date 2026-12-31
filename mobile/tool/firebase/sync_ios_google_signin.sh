#!/usr/bin/env bash
set -euo pipefail

# Syncs per-environment iOS Google Sign-In OAuth settings from the gitignored
# mobile/ios/Runner/GoogleService-Info.plist into the gitignored
# mobile/ios/Flutter/GoogleSignIn.local.xcconfig so Info.plist expands
# $(GOOGLE_IOS_CLIENT_ID) and $(GOOGLE_REVERSED_CLIENT_ID) without committing
# production credentials.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOBILE_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
PLIST_PATH="${1:-$MOBILE_DIR/ios/Runner/GoogleService-Info.plist}"
OUT_PATH="$MOBILE_DIR/ios/Flutter/GoogleSignIn.local.xcconfig"

if [ ! -f "$PLIST_PATH" ]; then
  echo "Error: $PLIST_PATH not found. Run 'flutterfire configure' first." >&2
  exit 1
fi

CLIENT_ID="$(/usr/libexec/PlistBuddy -c 'Print :CLIENT_ID' "$PLIST_PATH")"
REVERSED_CLIENT_ID="$(/usr/libexec/PlistBuddy -c 'Print :REVERSED_CLIENT_ID' "$PLIST_PATH")"

if [ -z "$CLIENT_ID" ] || [ -z "$REVERSED_CLIENT_ID" ]; then
  echo "Error: CLIENT_ID or REVERSED_CLIENT_ID is missing in $PLIST_PATH." >&2
  exit 1
fi

cat > "$OUT_PATH" <<EOF
// Auto-generated from GoogleService-Info.plist (gitignored).
GOOGLE_IOS_CLIENT_ID=$CLIENT_ID
GOOGLE_REVERSED_CLIENT_ID=$REVERSED_CLIENT_ID
EOF

echo "Wrote iOS Google Sign-In xcconfig to $OUT_PATH"
