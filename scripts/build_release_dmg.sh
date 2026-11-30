#!/bin/bash
#
# build_release_dmg.sh — Strict macOS build, signing, Apple notarization, and DMG packager.
#
# Modes:
#   Local ad-hoc build (default, for local testing only):
#     ./scripts/build_release_dmg.sh --local
#
#   Strict public release mode (requires DEVELOPER_ID & NOTARY_PROFILE; fails on any verification error):
#     DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" \
#     NOTARY_PROFILE="ResaleAI-Notary" \
#     ./scripts/build_release_dmg.sh --release [--expected-version 1.3]
#

set -euo pipefail

MODE="local"
EXPECTED_VERSION=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --release)
      MODE="release"
      shift
      ;;
    --local)
      MODE="local"
      shift
      ;;
    --expected-version)
      EXPECTED_VERSION="${2:-}"
      if [[ -z "$EXPECTED_VERSION" ]]; then
        echo "ERROR: --expected-version requires a value (e.g. 1.3)" >&2
        exit 1
      fi
      shift 2
      ;;
    *)
      echo "ERROR: Unknown argument: $1" >&2
      echo "Usage: $0 [--local | --release] [--expected-version X.Y]" >&2
      exit 1
      ;;
  esac
done

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SCHEME="ResaleAI"
RELEASE_DIR="$PROJECT_DIR/release"
APP_NAME="ResaleAI.app"
DMG_NAME="ResaleAI.dmg"

# Isolated temporary workspace cleaned up automatically on exit
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/ResaleAI.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

DERIVED_DATA="$WORK_DIR/DerivedData"
STAGE_DIR="$WORK_DIR/DMGStage"
TMP_DMG="$WORK_DIR/$DMG_NAME"

# Resolve Xcode developer directory dynamically (no hardcoded assumption)
if [[ -z "${DEVELOPER_DIR:-}" ]]; then
  ACTIVE_DEV_DIR="$(xcode-select -p 2>/dev/null || true)"
  if [[ "$ACTIVE_DEV_DIR" == *"Xcode"* && -x "$ACTIVE_DEV_DIR/usr/bin/xcodebuild" ]]; then
    export DEVELOPER_DIR="$ACTIVE_DEV_DIR"
  elif [[ -d "/Applications/Xcode.app/Contents/Developer" ]]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
  else
    echo "ERROR: Full Xcode installation not found. Set DEVELOPER_DIR or run xcode-select." >&2
    exit 1
  fi
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "ERROR: xcodebuild not available in DEVELOPER_DIR=$DEVELOPER_DIR" >&2
  exit 1
fi

if [[ "$MODE" == "release" ]]; then
  if [[ -z "${DEVELOPER_ID:-}" || -z "${NOTARY_PROFILE:-}" ]]; then
    echo "ERROR: Strict --release mode requires both DEVELOPER_ID and NOTARY_PROFILE environment variables." >&2
    exit 1
  fi
fi

echo "=== 1. Building Release $APP_NAME (mode=$MODE) ==="
mkdir -p "$RELEASE_DIR"

if [[ "$MODE" == "release" ]]; then
  xcodebuild \
    -project "$PROJECT_DIR/ResaleAI.xcodeproj" \
    -scheme "$SCHEME" \
    -configuration Release \
    -derivedDataPath "$DERIVED_DATA" \
    ENABLE_HARDENED_RUNTIME=YES \
    CODE_SIGN_STYLE=Manual \
    CODE_SIGN_IDENTITY="$DEVELOPER_ID" \
    OTHER_CODE_SIGN_FLAGS="--timestamp --options=runtime" \
    build
else
  xcodebuild \
    -project "$PROJECT_DIR/ResaleAI.xcodeproj" \
    -scheme "$SCHEME" \
    -configuration Release \
    -derivedDataPath "$DERIVED_DATA" \
    ENABLE_HARDENED_RUNTIME=YES \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_REQUIRED=NO \
    build
fi

BUILT_APP="$DERIVED_DATA/Build/Products/Release/$APP_NAME"
if [[ ! -d "$BUILT_APP" ]]; then
  echo "ERROR: Built app not found at $BUILT_APP" >&2
  exit 1
fi

# Verify bundle version consistency
APP_SHORT_VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$BUILT_APP/Contents/Info.plist")"
APP_BUILD_VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$BUILT_APP/Contents/Info.plist")"
echo "Built version: $APP_SHORT_VERSION ($APP_BUILD_VERSION)"

if [[ -n "$EXPECTED_VERSION" && "$APP_SHORT_VERSION" != "$EXPECTED_VERSION" ]]; then
  echo "ERROR: Version mismatch! Expected $EXPECTED_VERSION, built bundle has $APP_SHORT_VERSION." >&2
  exit 1
fi

if [[ "$MODE" == "release" ]]; then
  echo "=== 2. Verifying App Code Signature (strict) ==="
  codesign --verify --deep --strict --verbose=2 "$BUILT_APP"
fi

echo "=== 3. Packaging Drag-to-Applications DMG ==="
mkdir -p "$STAGE_DIR"
cp -R "$BUILT_APP" "$STAGE_DIR/$APP_NAME"
ln -s /Applications "$STAGE_DIR/Applications"

hdiutil create \
  -volname "ResaleAI" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$TMP_DMG"

if [[ "$MODE" == "release" ]]; then
  echo "=== 4. Signing DMG ==="
  codesign --force --sign "$DEVELOPER_ID" --timestamp "$TMP_DMG"
  codesign --verify --verbose=2 "$TMP_DMG"

  echo "=== 5. Submitting DMG to Apple Notary Service ==="
  xcrun notarytool submit "$TMP_DMG" \
    --keychain-profile "$NOTARY_PROFILE" \
    --wait

  echo "=== 6. Stapling & Assessing Gatekeeper Trust (strict) ==="
  xcrun stapler staple "$TMP_DMG"
  xcrun stapler validate "$TMP_DMG"
  spctl --assess --type open --context context:primary-signature -v "$TMP_DMG"
else
  echo "NOTE: Local ad-hoc build complete (not signed/notarized for public distribution)."
fi

mv -f "$TMP_DMG" "$RELEASE_DIR/$DMG_NAME"
echo "=== Done! Verified DMG saved to: $RELEASE_DIR/$DMG_NAME ==="
