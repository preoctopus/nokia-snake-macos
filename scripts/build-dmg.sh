#!/usr/bin/env bash
# Builds NokiaSnake.app (release) and packages it into a compressed macOS .dmg
# installer containing NokiaSnake.app and an Applications symlink.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="NokiaSnake"
VERSION="${VERSION:-1.0.0}"
ARCH="$(uname -m)"
APP_BUNDLE="${ROOT_DIR}/${APP_NAME}.app"
DMG_NAME="${APP_NAME}-${VERSION}-${ARCH}.dmg"
DMG_PATH="${ROOT_DIR}/${DMG_NAME}"
STAGE_DIR="/tmp/${APP_NAME}-dmg-stage"

# Ensure a fresh release app bundle exists before packaging.
bash "${ROOT_DIR}/scripts/build-app.sh"

echo "Staging DMG contents in ${STAGE_DIR}..."
rm -rf "${STAGE_DIR}" "${DMG_PATH}"
mkdir -p "${STAGE_DIR}"
cp -R "${APP_BUNDLE}" "${STAGE_DIR}/${APP_NAME}.app"
ln -s /Applications "${STAGE_DIR}/Applications"

echo "Creating compressed disk image ${DMG_NAME}..."
hdiutil create \
    -volname "Nokia Snake ${VERSION}" \
    -srcfolder "${STAGE_DIR}" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "${DMG_PATH}"

rm -rf "${STAGE_DIR}"

echo "Verifying ${DMG_NAME}..."
hdiutil verify "${DMG_PATH}"

echo "SHA-256 checksum:"
shasum -a 256 "${DMG_PATH}"
echo "Done! Built ${DMG_PATH}"
