# Shared by the other scripts. Everything they make goes in build/, which git ignores.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
SIM="${SIM:-iPhone 18 Pro}"
APP_ID="cc.laaguid.Superset"
OUT="$PWD/build"
DERIVED="$OUT/DerivedData"
SIM_APP="$DERIVED/Build/Products/Debug-iphonesimulator/Superset.app"
mkdir -p "$OUT"

# Only what matters from an xcodebuild log. "Metadata" warnings are Xcode's own noise.
problems() { grep -E "error:|warning: [^M]|✘|Test run with" "$1" | sort -u || true; }

boot() { xcrun simctl bootstatus "$SIM" -b >/dev/null; }
launch() {
  xcrun simctl install "$SIM" "$SIM_APP"
  xcrun simctl launch --terminate-running-process "$SIM" "$APP_ID"
}
