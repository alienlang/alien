#!/usr/bin/env bash
# Archive and export a signed AlienPic .ipa for TestFlight (optional --upload-testflight).
set -euo pipefail

IOS_DIR="$(cd "$(dirname "$0")" && pwd)"
UPLOAD=0
SKIP_BUNDLE=0

while [ $# -gt 0 ]; do
  case "$1" in
    --upload-testflight) UPLOAD=1; shift ;;
    --skip-bundle) SKIP_BUNDLE=1; shift ;;
    -h|--help)
      echo "Usage: $0 [--upload-testflight] [--skip-bundle]"
      exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

XCCONFIG="$IOS_DIR/LocalSigning.xcconfig"
if [ ! -f "$XCCONFIG" ] || [ ! -f "$IOS_DIR/ExportOptions.plist" ]; then
  echo "Missing LocalSigning.xcconfig or ExportOptions.plist in $IOS_DIR." >&2
  echo "Copy both *.example templates locally (gitignored) and set your personal Apple Team ID." >&2
  exit 1
fi

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen not found. Install via: brew install xcodegen" >&2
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

(cd "$IOS_DIR" && xcodegen generate)

ARCHIVE="$IOS_DIR/build/AlienPic.xcarchive"
EXPORT_DIR="$IOS_DIR/build/Export"
PLIST_USED="$IOS_DIR/ExportOptions.plist"
TMP_PLIST=""
trap 'if [ -n "$TMP_PLIST" ]; then rm -f "$TMP_PLIST"; fi' EXIT

if [ "$UPLOAD" -eq 1 ]; then
  TMP_PLIST="$(mktemp)"
  cp "$PLIST_USED" "$TMP_PLIST"
  /usr/libexec/PlistBuddy -c "Set :destination upload" "$TMP_PLIST"
  PLIST_USED="$TMP_PLIST"
fi

echo "==> Archiving AlienPic Release build"
xcodebuild \
  -project "$IOS_DIR/AlienPic.xcodeproj" \
  -scheme AlienPic \
  -configuration Release \
  -sdk iphoneos \
  -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates \
  archive | redact_team

echo "==> Running xcodebuild -exportArchive (upload=$UPLOAD)"
xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportPath "$EXPORT_DIR" \
  -exportOptionsPlist "$PLIST_USED" \
  -allowProvisioningUpdates | redact_team

echo "==> Archive complete: $ARCHIVE"
if [ "$UPLOAD" -eq 0 ]; then
  echo "==> Exported IPA directory: $EXPORT_DIR (upload via Xcode Organizer or Apple Transporter)"
fi
