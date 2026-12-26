#!/bin/bash
# Runs all unit tests, then opens the tested build in the simulator.
source "$(dirname "$0")/common.sh"
boot
tests() {
  xcodebuild test -scheme Superset -destination "platform=iOS Simulator,name=$SIM" \
    -derivedDataPath "$DERIVED" -only-testing:SupersetTests \
    -test-timeouts-enabled YES -maximum-test-execution-time-allowance 60 >"$OUT/test.log" 2>&1
}
# The simulator sometimes fails to start the test app. Only then, once more.
passed=0
tests && passed=1
if [ $passed = 0 ] && grep -q "failed to launch" "$OUT/test.log"; then
  echo "The simulator didn't start the tests, trying once more"
  tests && passed=1
fi
problems "$OUT/test.log"
[ $passed = 1 ] || { echo "Tests failed: $OUT/test.log"; exit 1; }
launch
