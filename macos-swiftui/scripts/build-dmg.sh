#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SWIFT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${SWIFT_ROOT}/.." && pwd)"

ARCH="${1:-$(uname -m)}"
case "${ARCH}" in
  arm64|aarch64)
    GO_ARCH="arm64"
    SWIFT_ARCH="arm64"
    ;;
  x86_64|amd64)
    GO_ARCH="amd64"
    SWIFT_ARCH="x86_64"
    ;;
  *)
    echo "Unsupported architecture: ${ARCH}" >&2
    exit 1
    ;;
esac

DIST_DIR="${SWIFT_ROOT}/dist"
APP_BUNDLE="${DIST_DIR}/QuanClash.app"
DMG_PATH="${DIST_DIR}/QuanClash-SwiftUI-macos-${GO_ARCH}.dmg"

rm -rf "${DIST_DIR}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"

echo "==> [1/4] Building Go core (QuanClashCore) for darwin/${GO_ARCH}..."
(
  cd "${REPO_ROOT}/core"
  CGO_ENABLED=0 GOOS=darwin GOARCH="${GO_ARCH}" \
    go build -tags=with_gvisor -trimpath -ldflags="-s -w" \
    -o "${APP_BUNDLE}/Contents/MacOS/QuanClashCore" .
)
chmod +x "${APP_BUNDLE}/Contents/MacOS/QuanClashCore"

echo "==> [2/4] Building SwiftUI executable (QuanClashMac) for ${SWIFT_ARCH}..."
(
  cd "${SWIFT_ROOT}"
  swift build -c release --arch "${SWIFT_ARCH}"
  BIN_DIR="$(swift build -c release --arch "${SWIFT_ARCH}" --show-bin-path)"
  cp "${BIN_DIR}/QuanClashMac" "${APP_BUNDLE}/Contents/MacOS/QuanClashMac"
)
chmod +x "${APP_BUNDLE}/Contents/MacOS/QuanClashMac"

echo "==> [3/4] Assembling QuanClash.app bundle..."
cp "${SWIFT_ROOT}/Resources/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"

# Generate AppIcon.icns from existing Flutter macOS app icon PNGs when iconutil is available.
ICONSET_SRC="${REPO_ROOT}/macos/Runner/Assets.xcassets/AppIcon.appiconset"
if [ -d "${ICONSET_SRC}" ] && command -v iconutil >/dev/null 2>&1; then
  TMP_ICONSET="${DIST_DIR}/AppIcon.iconset"
  mkdir -p "${TMP_ICONSET}"
  [ -f "${ICONSET_SRC}/app_icon_16.png" ] && cp "${ICONSET_SRC}/app_icon_16.png" "${TMP_ICONSET}/icon_16x16.png"
  [ -f "${ICONSET_SRC}/app_icon_32.png" ] && cp "${ICONSET_SRC}/app_icon_32.png" "${TMP_ICONSET}/icon_16x16@2x.png"
  [ -f "${ICONSET_SRC}/app_icon_32.png" ] && cp "${ICONSET_SRC}/app_icon_32.png" "${TMP_ICONSET}/icon_32x32.png"
  [ -f "${ICONSET_SRC}/app_icon_64.png" ] && cp "${ICONSET_SRC}/app_icon_64.png" "${TMP_ICONSET}/icon_32x32@2x.png"
  [ -f "${ICONSET_SRC}/app_icon_128.png" ] && cp "${ICONSET_SRC}/app_icon_128.png" "${TMP_ICONSET}/icon_128x128.png"
  [ -f "${ICONSET_SRC}/app_icon_256.png" ] && cp "${ICONSET_SRC}/app_icon_256.png" "${TMP_ICONSET}/icon_128x128@2x.png"
  [ -f "${ICONSET_SRC}/app_icon_256.png" ] && cp "${ICONSET_SRC}/app_icon_256.png" "${TMP_ICONSET}/icon_256x256.png"
  [ -f "${ICONSET_SRC}/app_icon_512.png" ] && cp "${ICONSET_SRC}/app_icon_512.png" "${TMP_ICONSET}/icon_256x256@2x.png"
  [ -f "${ICONSET_SRC}/app_icon_512.png" ] && cp "${ICONSET_SRC}/app_icon_512.png" "${TMP_ICONSET}/icon_512x512.png"
  [ -f "${ICONSET_SRC}/app_icon_1024.png" ] && cp "${ICONSET_SRC}/app_icon_1024.png" "${TMP_ICONSET}/icon_512x512@2x.png"
  iconutil -c icns "${TMP_ICONSET}" -o "${APP_BUNDLE}/Contents/Resources/AppIcon.icns" || true
  rm -rf "${TMP_ICONSET}"
fi

codesign --force --deep --sign - "${APP_BUNDLE}" || true

echo "==> [4/4] Packaging DMG: ${DMG_PATH}"
STAGE_DIR="${DIST_DIR}/dmg-stage"
mkdir -p "${STAGE_DIR}"
cp -R "${APP_BUNDLE}" "${STAGE_DIR}/"
ln -s /Applications "${STAGE_DIR}/Applications"
hdiutil create -volname "QuanClash" -srcfolder "${STAGE_DIR}" -ov -format UDZO "${DMG_PATH}"
rm -rf "${STAGE_DIR}"

echo "Done: ${DMG_PATH}"
