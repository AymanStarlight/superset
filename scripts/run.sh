#!/bin/bash
# Builds Superset and opens it in the simulator.
source "$(dirname "$0")/common.sh"
boot
if ! xcodebuild build -scheme Superset -destination "platform=iOS Simulator,name=$SIM" \
  -derivedDataPath "$DERIVED" >"$OUT/run.log" 2>&1; then
  problems "$OUT/run.log"; echo "Build failed: $OUT/run.log"; exit 1
fi
problems "$OUT/run.log"
launch
