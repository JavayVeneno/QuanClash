#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
SWIFT_DIR="$ROOT_DIR/macos_swift"
BUILD_CONFIG="${1:-release}"
OUT_DIR="$SWIFT_DIR/build"
APP_BUNDLE="$OUT_DIR/QuanClash.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "==> Building QuanClash native SwiftUI app ($BUILD_CONFIG)..."
cd "$SWIFT_DIR"
SWIFT_EXTRA_ARGS=()
if [[ "${SWIFTPM_DISABLE_SANDBOX:-0}" == "1" ]]; then
  SWIFT_EXTRA_ARGS+=(--disable-sandbox)
fi
swift build -c "$BUILD_CONFIG" ${SWIFT_EXTRA_ARGS[@]+"${SWIFT_EXTRA_ARGS[@]}"}

BIN_PATH="$(swift build -c "$BUILD_CONFIG" ${SWIFT_EXTRA_ARGS[@]+"${SWIFT_EXTRA_ARGS[@]}"} --show-bin-path)/QuanClash"
if [[ ! -x "$BIN_PATH" ]]; then
  echo "Error: compiled binary not found at $BIN_PATH" >&2
  exit 1
fi

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/QuanClash"
chmod +x "$MACOS_DIR/QuanClash"

# Copy SwiftPM resource bundle if generated so Bundle.module never fails inside .app
BIN_DIR="$(dirname "$BIN_PATH")"
if [[ -d "$BIN_DIR/QuanClash_QuanClash.bundle" ]]; then
  cp -R "$BIN_DIR/QuanClash_QuanClash.bundle" "$RESOURCES_DIR/"
fi

# Bundle QuanClashCore if already built
for CORE_CANDIDATE in \
  "$ROOT_DIR/libclash/macos/QuanClashCore" \
  "$SWIFT_DIR/Resources/QuanClashCore"; do
  if [[ -x "$CORE_CANDIDATE" ]]; then
    echo "==> Embedding QuanClashCore from $CORE_CANDIDATE"
    cp "$CORE_CANDIDATE" "$MACOS_DIR/QuanClashCore"
    chmod +x "$MACOS_DIR/QuanClashCore"
    break
  fi
done

# Optionally bundle Seraph Rust kernel when present (QuanClash stays valid without it)
for SERAPH_CANDIDATE in \
  "${SERAPH_BIN:-}" \
  "$ROOT_DIR/libclash/macos/seraph" \
  "$SWIFT_DIR/Resources/seraph" \
  "$ROOT_DIR/../Seraph/target/release/seraph"; do
  if [[ -n "$SERAPH_CANDIDATE" && -x "$SERAPH_CANDIDATE" ]]; then
    echo "==> Embedding optional Seraph kernel from $SERAPH_CANDIDATE"
    cp "$SERAPH_CANDIDATE" "$MACOS_DIR/seraph"
    chmod +x "$MACOS_DIR/seraph"
    break
  fi
done

# Bundle GeoIP / GeoSite / ASN databases so mihomo never blocks on GitHub downloads on first run
GEO_SRC_DIR="$ROOT_DIR/assets/data"
if [[ -d "$GEO_SRC_DIR" ]]; then
  mkdir -p "$RESOURCES_DIR/geo"
  for GEO_FILE in GEOIP.metadb GEOIP.dat GEOSITE.dat ASN.mmdb; do
    if [[ -f "$GEO_SRC_DIR/$GEO_FILE" ]]; then
      echo "==> Embedding Geo database: $GEO_FILE"
      cp "$GEO_SRC_DIR/$GEO_FILE" "$RESOURCES_DIR/geo/$GEO_FILE"
    fi
  done
fi

# Embed Windows-consistent QuanClash brand icon.png directly in app Resources
BRAND_ICON_PNG="$ROOT_DIR/assets/images/icon.png"
if [[ -f "$BRAND_ICON_PNG" ]]; then
  echo "==> Embedding QuanClash brand icon.png"
  cp "$BRAND_ICON_PNG" "$RESOURCES_DIR/icon.png"
fi

# Generate AppIcon.icns using sculpted macOS squircle icon derived from assets/images/icon.png
ICON_1024="$ROOT_DIR/assets/images/icon.png"
if [[ ! -f "$ICON_1024" ]]; then
  ICON_1024="$ROOT_DIR/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_1024.png"
fi
SQUIRCLE_1024="$OUT_DIR/AppIconSquircle1024.png"
if [[ -f "$ICON_1024" ]] && [[ -f "$SWIFT_DIR/scripts/render_squircle_icon.swift" ]]; then
  if CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/qc-clang-cache}" swift "$SWIFT_DIR/scripts/render_squircle_icon.swift" "$ICON_1024" "$SQUIRCLE_1024" 2>/dev/null; then
    ICON_1024="$SQUIRCLE_1024"
  fi
fi
if [[ -f "$ICON_1024" ]] && command -v sips >/dev/null 2>&1; then
  TMP_ICONSET="$OUT_DIR/AppIcon.iconset"
  rm -rf "$TMP_ICONSET"
  mkdir -p "$TMP_ICONSET"
  sips -s format png -z 16 16     "$ICON_1024" --out "$TMP_ICONSET/icon_16x16.png"      >/dev/null
  sips -s format png -z 32 32     "$ICON_1024" --out "$TMP_ICONSET/icon_16x16@2x.png"   >/dev/null
  sips -s format png -z 32 32     "$ICON_1024" --out "$TMP_ICONSET/icon_32x32.png"      >/dev/null
  sips -s format png -z 64 64     "$ICON_1024" --out "$TMP_ICONSET/icon_32x32@2x.png"   >/dev/null
  sips -s format png -z 128 128   "$ICON_1024" --out "$TMP_ICONSET/icon_128x128.png"    >/dev/null
  sips -s format png -z 256 256   "$ICON_1024" --out "$TMP_ICONSET/icon_128x128@2x.png" >/dev/null
  sips -s format png -z 256 256   "$ICON_1024" --out "$TMP_ICONSET/icon_256x256.png"    >/dev/null
  sips -s format png -z 512 512   "$ICON_1024" --out "$TMP_ICONSET/icon_256x256@2x.png" >/dev/null
  sips -s format png -z 512 512   "$ICON_1024" --out "$TMP_ICONSET/icon_512x512.png"    >/dev/null
  sips -s format png -z 1024 1024 "$ICON_1024" --out "$TMP_ICONSET/icon_512x512@2x.png" >/dev/null
  if ! (command -v iconutil >/dev/null 2>&1 && iconutil -c icns "$TMP_ICONSET" -o "$RESOURCES_DIR/AppIcon.icns" 2>/dev/null); then
    python3 - "$TMP_ICONSET" "$RESOURCES_DIR/AppIcon.icns" <<'PY'
import pathlib, struct, sys
src, dst = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
chunks = []
for ostype, fname in [
    (b'icp4', 'icon_16x16.png'),
    (b'icp5', 'icon_32x32.png'),
    (b'ic11', 'icon_16x16@2x.png'),
    (b'ic12', 'icon_32x32@2x.png'),
    (b'ic07', 'icon_128x128.png'),
    (b'ic13', 'icon_128x128@2x.png'),
    (b'ic08', 'icon_256x256.png'),
    (b'ic14', 'icon_256x256@2x.png'),
    (b'ic09', 'icon_512x512.png'),
    (b'ic10', 'icon_512x512@2x.png'),
]:
    data = (src / fname).read_bytes()
    chunks.append(ostype + struct.pack('>I', len(data) + 8) + data)
body = b''.join(chunks)
dst.write_bytes(b'icns' + struct.pack('>I', len(body) + 8) + body)
PY
  fi
  rm -rf "$TMP_ICONSET"
fi

APP_VERSION="${APP_VERSION:-}"
if [[ -z "$APP_VERSION" && -f "$ROOT_DIR/pubspec.yaml" ]]; then
  APP_VERSION="$(sed -nE 's/^version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.]+)?).*/\1/p' "$ROOT_DIR/pubspec.yaml" | head -n 1)"
fi
APP_VERSION="${APP_VERSION:-0.1.2}"

cat > "$CONTENTS_DIR/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleDisplayName</key>
  <string>QuanClash</string>
  <key>CFBundleExecutable</key>
  <string>QuanClash</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.quanclash.macos.swift</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>QuanClash</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${APP_VERSION}</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>CFBundleURLTypes</key>
  <array>
    <dict>
      <key>CFBundleURLName</key>
      <string>QuanClash Subscription</string>
      <key>CFBundleURLSchemes</key>
      <array>
        <string>clash</string>
        <string>clashmeta</string>
        <string>quanclash</string>
      </array>
    </dict>
  </array>
</dict>
</plist>
PLIST

if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true
fi

echo "==> Packaged native macOS app at: $APP_BUNDLE"
