#!/bin/bash
# Builds Superset, installs it on the connected iPhone and opens it.
source "$(dirname "$0")/common.sh"
xcrun devicectl list devices --json-output "$OUT/devices.json" >/dev/null 2>&1
PHONE=$(python3 - "$OUT/devices.json" <<'P'
import json, sys
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    hardware = d["hardwareProperties"]
    if (hardware.get("reality") == "physical" and hardware.get("deviceType") == "iPhone"
            and d["connectionProperties"].get("tunnelState") != "unavailable"):
        print(hardware["udid"]); break
P
)
[ -n "$PHONE" ] || { echo "No iPhone connected"; exit 1; }
if ! xcodebuild build -scheme Superset -destination "platform=iOS,id=$PHONE" \
  -derivedDataPath "$DERIVED" >"$OUT/phone.log" 2>&1; then
  problems "$OUT/phone.log"; echo "Build failed: $OUT/phone.log"; exit 1
fi
xcrun devicectl device install app --device "$PHONE" \
  "$DERIVED/Build/Products/Debug-iphoneos/Superset.app" >"$OUT/install.log" 2>&1 \
  || { tail -5 "$OUT/install.log"; exit 1; }
xcrun devicectl device process launch --terminate-existing --device "$PHONE" "$APP_ID" 2>&1 | tail -1
