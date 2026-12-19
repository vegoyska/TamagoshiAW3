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

echo "=== 2. Checking installed SDKs ==="
xcodebuild -showsdks

echo "=== 3. Running SwiftPM unit tests (TamagoshiCoreTests) ==="
swift test

echo "=== 4. Generating assets and decoupled Xcode project via Python ==="
python3 scripts/generate_assets.py
python3 scripts/generate_xcodeproj.py

SYMROOT_DIR="$(pwd)/build/sym"
rm -rf "${SYMROOT_DIR}" build/ipa

build_watch() {
  xcodebuild build \
    -project TamagoshiAW3.xcodeproj \
    -target TamagoshiWatch \
    -configuration Release \
    -sdk watchos \
    ARCHS="armv7k arm64_32" \
    ONLY_ACTIVE_ARCH=NO \
    SYMROOT="${SYMROOT_DIR}" \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGNING_ALLOWED=NO \
    ENABLE_BITCODE=NO
}

echo "=== 5. Building TamagoshiWatch (watchOS 8.0: armv7k + arm64_32) ==="
if ! build_watch; then
  echo "Initial watchOS build failed — attempting 'xcodebuild -downloadPlatform watchOS' and retrying once..."
  xcodebuild -downloadPlatform watchOS
  build_watch
fi

echo "=== 6. Building TamagoshiHost (iOS 15.0: arm64) ==="
xcodebuild build \
  -project TamagoshiAW3.xcodeproj \
  -target TamagoshiHost \
  -configuration Release \
  -sdk iphoneos \
  ARCHS="arm64" \
  ONLY_ACTIVE_ARCH=NO \
  SYMROOT="${SYMROOT_DIR}" \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  ENABLE_BITCODE=NO

HOST_APP="${SYMROOT_DIR}/Release-iphoneos/TamagoshiHost.app"
WATCH_APP="${SYMROOT_DIR}/Release-watchos/TamagoshiWatch.app"

if [ ! -d "${WATCH_APP}" ]; then
  echo "ERROR: TamagoshiWatch.app not found at ${WATCH_APP}"
  find "${SYMROOT_DIR}" -maxdepth 4
  exit 1
fi
if [ ! -d "${HOST_APP}" ]; then
  echo "ERROR: TamagoshiHost.app not found at ${HOST_APP}"
  find "${SYMROOT_DIR}" -maxdepth 4
  exit 1
fi

echo "=== 7. Embedding TamagoshiWatch.app into TamagoshiHost.app/Watch/ ==="
rm -rf "${HOST_APP}/Watch"
mkdir -p "${HOST_APP}/Watch"
cp -R "${WATCH_APP}" "${HOST_APP}/Watch/"

HOST_BIN="${HOST_APP}/TamagoshiHost"
WATCH_BIN="${HOST_APP}/Watch/TamagoshiWatch.app/TamagoshiWatch"

echo "=== 8. Verifying Mach-O architectures (arm64 host + armv7k watch) ==="
HOST_LIPO="$(lipo -info "${HOST_BIN}")"
WATCH_LIPO="$(lipo -info "${WATCH_BIN}")"
echo "iOS Host binary:   ${HOST_LIPO}"
echo "Watch app binary:  ${WATCH_LIPO}"

if [[ "${HOST_LIPO}" != *"arm64"* ]]; then
  echo "ERROR: Missing arm64 slice in TamagoshiHost!"
  exit 1
fi
if [[ "${WATCH_LIPO}" != *"armv7k"* ]]; then
  echo "ERROR: Missing armv7k slice in TamagoshiWatch! Binary will NOT run on Apple Watch Series 3."
  exit 1
fi

echo "=== 9. Verifying compiled Watch Info.plist ==="
plutil -p "${HOST_APP}/Watch/TamagoshiWatch.app/Info.plist"

echo "=== 10. Packaging WatchBridge-compatible unsigned IPA ==="
mkdir -p build/ipa/Payload
cp -R "${HOST_APP}" build/ipa/Payload/
(
  cd build/ipa
  zip -qr "TamagoshiAW3-Series3-Unsigned.ipa" Payload
  rm -rf Payload
)

ls -lh build/ipa/TamagoshiAW3-Series3-Unsigned.ipa
echo "SUCCESS: build/ipa/TamagoshiAW3-Series3-Unsigned.ipa is ready for WatchBridge!"
