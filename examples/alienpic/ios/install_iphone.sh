#!/usr/bin/env bash
# Build, sign (using gitignored LocalSigning.xcconfig), and install AlienPic onto a physical iPhone.
set -euo pipefail

IOS_DIR="$(cd "$(dirname "$0")" && pwd)"
DEVICE=""
SKIP_BUNDLE=0

while [ $# -gt 0 ]; do
  case "$1" in
    --device)
      if [ $# -lt 2 ]; then echo "--device requires a value" >&2; exit 2; fi
      DEVICE="$2"; shift 2 ;;
    --skip-bundle) SKIP_BUNDLE=1; shift ;;
    -h|--help)
      echo "Usage: $0 [--device <UDID_OR_NAME>] [--skip-bundle]"
      exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

XCCONFIG="$IOS_DIR/LocalSigning.xcconfig"
if [ ! -f "$XCCONFIG" ]; then
  echo "Missing $XCCONFIG." >&2
  echo "Copy LocalSigning.xcconfig.example -> LocalSigning.xcconfig and set DEVELOPMENT_TEAM." >&2
  exit 1
fi

TEAM_ID="$(awk -F= '/^[[:space:]]*DEVELOPMENT_TEAM[[:space:]]*=/{gsub(/[[:space:]]/,"",$2); print $2; exit}' "$XCCONFIG")"
redact_team() {
  if [ -n "$TEAM_ID" ]; then
    sed "s/${TEAM_ID}/<TEAM_REDACTED>/g"
  else
    cat
  fi
}

if [ "$SKIP_BUNDLE" -eq 0 ]; then
  "$IOS_DIR/build_ios_bundle.sh"
fi

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen not found. Install via: brew install xcodegen" >&2
  exit 1
fi

echo "==> Generating Xcode project via XcodeGen"
(cd "$IOS_DIR" && xcodegen generate)

DERIVED="$IOS_DIR/build/DerivedData"
echo "==> Building signed Release iOS app"
xcodebuild \
  -project "$IOS_DIR/AlienPic.xcodeproj" \
  -scheme AlienPic \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath "$DERIVED" \
  -allowProvisioningUpdates \
  build | redact_team

APP_PATH="$DERIVED/Build/Products/Release-iphoneos/AlienPic.app"
if [ ! -d "$APP_PATH" ]; then
  echo "Build did not produce $APP_PATH" >&2
  exit 1
fi

if [ -z "$DEVICE" ]; then
  echo "==> Detecting connected iOS device via xcrun devicectl"
  DEV_JSON="$(mktemp)"
  trap 'rm -f "$DEV_JSON"' EXIT
  xcrun devicectl list devices --json-output "$DEV_JSON" >/dev/null 2>&1 || true
  DEVICE="$(python3 - "$DEV_JSON" <<'PY'
import json, sys
try:
    d = json.load(open(sys.argv[1]))
    for dev in d.get("result", {}).get("devices", []):
        st = (dev.get("connectionProperties", {}).get("tunnelState") or "").lower()
        plat = (dev.get("hardwareProperties", {}).get("platform") or "").lower()
        if plat == "ios" and st in ("connected", "available"):
            print(dev.get("identifier", ""))
            break
except Exception:
    pass
PY
)"
fi
if [ -z "$DEVICE" ]; then
  echo "No connected iPhone found. Connect via USB/Wi-Fi or pass --device <ID>." >&2
  exit 1
fi

echo "==> Installing AlienPic.app onto iPhone"
xcrun devicectl device install app --device "$DEVICE" "$APP_PATH"
echo "==> AlienPic installed on your iPhone!"
