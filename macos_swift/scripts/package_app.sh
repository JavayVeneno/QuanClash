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

# Optionally bundle latest Seraph Rust kernel when present (QuanClash stays valid without it)
for RUST_BIN_DIR in /opt/homebrew/opt/rustup/bin "$HOME/.cargo/bin"; do
  if [[ -d "$RUST_BIN_DIR" && ":$PATH:" != *":$RUST_BIN_DIR:"* ]]; then
    export PATH="$RUST_BIN_DIR:$PATH"
  fi
done

SERAPH_PULL_LATEST="${SERAPH_PULL_LATEST:-1}"
SERAPH_REPO_URL="${SERAPH_REPO_URL:-https://github.com/JavayVeneno/Seraph.git}"
SERAPH_REF="${SERAPH_REF:-main}"
SERAPH_DIR="${SERAPH_DIR:-$ROOT_DIR/../Seraph}"
SERAPH_FORCE_REBUILD="${SERAPH_FORCE_REBUILD:-0}"
SERAPH_REQUIRED="${SERAPH_REQUIRED:-0}"

HOST_UNAME_ARCH="$(uname -m)"
if [[ "$HOST_UNAME_ARCH" == "arm64" || "$HOST_UNAME_ARCH" == "aarch64" ]]; then
  HOST_ARCH="arm64"
else
  HOST_ARCH="amd64"
fi

pick_newest_exec() {
  python3 - "$@" <<'PY'
import os, sys
best = ""
best_mtime = -1.0
for path in sys.argv[1:]:
    if not path:
        continue
    if os.path.isfile(path) and os.access(path, os.X_OK):
        mt = os.path.getmtime(path)
        if mt > best_mtime:
            best_mtime = mt
            best = path
print(best)
PY
}

file_mtime_int() {
  python3 - "$1" <<'PY'
import os, sys
p = sys.argv[1]
print(int(os.path.getmtime(p)) if p and os.path.isfile(p) else 0)
PY
}

SERAPH_COMMIT_SHA=""
SERAPH_SRC_DIR=""
if [[ -z "${SERAPH_BIN:-}" && "$SERAPH_PULL_LATEST" == "1" ]]; then
  if [[ -d "$SERAPH_DIR/.git" ]]; then
    SERAPH_SRC_DIR="$SERAPH_DIR"
    if [[ -z "$(git -C "$SERAPH_SRC_DIR" status --porcelain 2>/dev/null || true)" ]]; then
      echo "==> Pulling latest Seraph ($SERAPH_REF) in $SERAPH_SRC_DIR..."
      if ! GIT_TERMINAL_PROMPT=0 git -C "$SERAPH_SRC_DIR" -c http.version=HTTP/1.1 pull --ff-only origin "$SERAPH_REF"; then
        echo "==> Warning: failed to pull Seraph; continuing with local HEAD" >&2
      fi
    else
      echo "==> Seraph working tree has local changes; skipping git pull"
    fi
  elif command -v git >/dev/null 2>&1 && command -v cargo >/dev/null 2>&1; then
    FALLBACK_SERAPH_DIR="$OUT_DIR/seraph-src"
    mkdir -p "$OUT_DIR"
    CLONE_URL="$SERAPH_REPO_URL"
    if [[ -n "${SERAPH_TOKEN:-}" && "$CLONE_URL" == https://github.com/* ]]; then
      CLONE_URL="https://x-access-token:${SERAPH_TOKEN}@${CLONE_URL#https://}"
    fi
    if [[ -d "$FALLBACK_SERAPH_DIR/.git" ]]; then
      echo "==> Updating Seraph clone ($SERAPH_REF) in $FALLBACK_SERAPH_DIR..."
      if GIT_TERMINAL_PROMPT=0 git -C "$FALLBACK_SERAPH_DIR" -c http.version=HTTP/1.1 pull --ff-only origin "$SERAPH_REF"; then
        SERAPH_SRC_DIR="$FALLBACK_SERAPH_DIR"
      else
        echo "==> Warning: failed to update Seraph clone; using cached commit if present" >&2
        SERAPH_SRC_DIR="$FALLBACK_SERAPH_DIR"
      fi
    else
      echo "==> Cloning Seraph ($SERAPH_REF) into $FALLBACK_SERAPH_DIR..."
      if GIT_TERMINAL_PROMPT=0 git -c http.version=HTTP/1.1 clone --depth 1 --branch "$SERAPH_REF" "$CLONE_URL" "$FALLBACK_SERAPH_DIR"; then
        SERAPH_SRC_DIR="$FALLBACK_SERAPH_DIR"
      else
        echo "==> Warning: failed to clone Seraph from $SERAPH_REPO_URL" >&2
      fi
    fi
  fi

  if [[ -n "$SERAPH_SRC_DIR" && -d "$SERAPH_SRC_DIR/.git" ]]; then
    SERAPH_COMMIT_SHA="$(git -C "$SERAPH_SRC_DIR" rev-parse --short HEAD 2>/dev/null || true)"
    SERAPH_COMMIT_EPOCH="$(git -C "$SERAPH_SRC_DIR" log -1 --format=%ct 2>/dev/null || echo 0)"
    NEWEST_SRC_BIN="$(pick_newest_exec \
      "$SERAPH_SRC_DIR/dist/macos-$HOST_ARCH/seraph" \
      "$SERAPH_SRC_DIR/target/release/seraph")"
    NEWEST_SRC_MTIME="$(file_mtime_int "$NEWEST_SRC_BIN")"
    if [[ "$SERAPH_FORCE_REBUILD" == "1" || -z "$NEWEST_SRC_BIN" || "$NEWEST_SRC_MTIME" -lt "$SERAPH_COMMIT_EPOCH" ]]; then
      if command -v cargo >/dev/null 2>&1; then
        echo "==> Building latest Seraph release binary (${SERAPH_COMMIT_SHA:-unknown})..."
        if ! (cd "$SERAPH_SRC_DIR" && cargo build --release --bin seraph); then
          echo "==> Warning: cargo build --release --bin seraph failed" >&2
        fi
      else
        echo "==> Warning: cargo not found; cannot rebuild stale Seraph binary" >&2
      fi
    else
      echo "==> Seraph binary is up to date with HEAD (${SERAPH_COMMIT_SHA:-unknown})"
    fi
  fi
fi

SELECTED_SERAPH=""
if [[ -n "${SERAPH_BIN:-}" && -x "${SERAPH_BIN:-}" ]]; then
  SELECTED_SERAPH="$SERAPH_BIN"
else
  LATEST_FROM_SRC="$(pick_newest_exec \
    "$SERAPH_DIR/dist/macos-$HOST_ARCH/seraph" \
    "$SERAPH_DIR/target/release/seraph" \
    "$OUT_DIR/seraph-src/target/release/seraph")"
  if [[ -n "$LATEST_FROM_SRC" ]]; then
    SELECTED_SERAPH="$LATEST_FROM_SRC"
    mkdir -p "$ROOT_DIR/libclash/macos"
    LIBCLASH_SERAPH="$ROOT_DIR/libclash/macos/seraph"
    if [[ "$SELECTED_SERAPH" != "$LIBCLASH_SERAPH" ]]; then
      cp "$SELECTED_SERAPH" "$LIBCLASH_SERAPH"
      chmod +x "$LIBCLASH_SERAPH"
    fi
  else
    SELECTED_SERAPH="$(pick_newest_exec \
      "$ROOT_DIR/libclash/macos/seraph" \
      "$SWIFT_DIR/Resources/seraph")"
  fi
fi

if [[ -n "$SELECTED_SERAPH" && -x "$SELECTED_SERAPH" ]]; then
  SERAPH_SIZE="$(wc -c < "$SELECTED_SERAPH" | tr -d ' ')"
  SERAPH_SHA="$(shasum -a 256 "$SELECTED_SERAPH" | awk '{print $1}')"
  echo "==> Embedding Seraph kernel from $SELECTED_SERAPH (commit=${SERAPH_COMMIT_SHA:-cached}, size=${SERAPH_SIZE}B, sha256=${SERAPH_SHA})"
  cp "$SELECTED_SERAPH" "$MACOS_DIR/seraph"
  chmod +x "$MACOS_DIR/seraph"
elif [[ "$SERAPH_REQUIRED" == "1" ]]; then
  echo "Error: SERAPH_REQUIRED=1 but no Seraph kernel binary could be found or built" >&2
  exit 1
fi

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
