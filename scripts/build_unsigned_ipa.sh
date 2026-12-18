#!/usr/bin/env bash
set -euo pipefail

echo "=== 1. Verifying Xcode version (Xcode 14.x required for Apple Watch Series 3 armv7k) ==="
XCODE_VER="$(xcodebuild -version | head -n 1)"
echo "Active: ${XCODE_VER}"
XCODE_MAJOR="$(echo "${XCODE_VER}" | awk '{print $2}' | cut -d. -f1)"
if [ "${XCODE_MAJOR}" -ge 15 ]; then
  echo "ERROR: Xcode ${XCODE_MAJOR} dropped 32-bit armv7k support needed by Apple Watch Series 3!"
  echo "Please run this script on macOS Ventura with Xcode 14.3 / 14.3.1."
  exit 1
fi

echo "=== 2. Running SwiftPM unit tests (TamagoshiCoreTests) ==="
swift test

echo "=== 3. Generating Xcode project with XcodeGen ==="
if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi
mkdir -p build
xcodegen generate --spec project.yml

echo "=== 4. Archiving unsigned iOS + embedded watchOS 8 (armv7k + arm64_32) app ==="
rm -rf build/TamagoshiAW3.xcarchive build/ipa
xcodebuild clean archive \
  -project TamagoshiAW3.xcodeproj \
  -scheme TamagoshiHost \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath build/TamagoshiAW3.xcarchive \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  ENABLE_BITCODE=NO

APP_PATH="build/TamagoshiAW3.xcarchive/Products/Applications/TamagoshiHost.app"
WATCH_BIN="${APP_PATH}/Watch/TamagoshiWatch.app/TamagoshiWatch"

echo "=== 5. Verifying embedded Watch bundle and armv7k slice ==="
if [ ! -f "${WATCH_BIN}" ]; then
  echo "ERROR: Embedded watch binary not found at ${WATCH_BIN}!"
  find build/TamagoshiAW3.xcarchive -maxdepth 5
  exit 1
fi

LIPO_OUT="$(lipo -info "${WATCH_BIN}")"
echo "Watch binary architectures: ${LIPO_OUT}"
if [[ "${LIPO_OUT}" != *"armv7k"* ]]; then
  echo "ERROR: Missing armv7k slice! Binary will NOT run on Apple Watch Series 3."
  exit 1
fi

echo "=== 6. Packaging WatchBridge-compatible unsigned IPA ==="
mkdir -p build/ipa/Payload
cp -R "${APP_PATH}" build/ipa/Payload/
(
  cd build/ipa
  zip -qr "TamagoshiAW3-Series3-Unsigned.ipa" Payload
  rm -rf Payload
)

ls -lh build/ipa/TamagoshiAW3-Series3-Unsigned.ipa
echo "SUCCESS: build/ipa/TamagoshiAW3-Series3-Unsigned.ipa is ready for WatchBridge!"
