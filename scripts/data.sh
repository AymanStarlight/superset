#!/bin/bash
# Keeps the simulator's workouts safe while you try things out:
#   scripts/data.sh save        before
#   scripts/data.sh restore     after
source "$(dirname "$0")/common.sh"
boot
LIBRARY="$(xcrun simctl get_app_container "$SIM" "$APP_ID" data)/Library"
STORE="$LIBRARY/Application Support"
SAVED="$OUT/data"
xcrun simctl terminate "$SIM" "$APP_ID" 2>/dev/null || true
case "${1:-}" in
  save)
    mkdir -p "$SAVED"
    rm -f "$SAVED"/default.store*
    cp "$STORE"/default.store* "$SAVED/"
    ;;
  restore)
    [ -f "$SAVED/default.store" ] || { echo "Nothing saved"; exit 1; }
    rm -f "$STORE"/default.store*
    cp "$SAVED"/default.store* "$STORE/"
    ;;
  *) echo "Usage: scripts/data.sh save|restore"; exit 1 ;;
esac
xcrun simctl launch "$SIM" "$APP_ID"
