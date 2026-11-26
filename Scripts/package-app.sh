#!/usr/bin/env bash
# Build a macOS .app bundle from the Swift package and zip it.
# Must run on macOS with Xcode / Swift 5.9+.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This packaging script must run on macOS." >&2
  exit 1
fi

DIST="$ROOT/dist"
APP="$DIST/LotRadio.app"
BIN_DIR="$APP/Contents/MacOS"
RES_DIR="$APP/Contents/Resources"
rm -rf "$DIST"
mkdir -p "$BIN_DIR" "$RES_DIR"

echo "==> Building LotRadio (release)"
ARCH_ARGS=()
if swift build --help 2>/dev/null | grep -q -- "--arch"; then
  ARCH_ARGS=(--arch arm64 --arch x86_64)
fi

if ! swift build -c release "${ARCH_ARGS[@]+"${ARCH_ARGS[@]}"}" --product LotRadio; then
  echo "Universal build failed; falling back to the runner's native architecture." >&2
  swift build -c release --product LotRadio
fi

BIN="$(swift build -c release --show-bin-path "${ARCH_ARGS[@]+"${ARCH_ARGS[@]}"}" 2>/dev/null || true)/LotRadio"
if [[ ! -x "$BIN" ]]; then
  BIN="$(swift build -c release --show-bin-path)/LotRadio"
fi
if [[ ! -x "$BIN" ]]; then
  echo "Could not find the LotRadio executable after build." >&2
  exit 1
fi

cp "$BIN" "$BIN_DIR/LotRadio"
chmod +x "$BIN_DIR/LotRadio"
cp "$ROOT/Scripts/Info.plist" "$APP/Contents/Info.plist"

# Icons: generate .icns when iconutil is available.
if [[ -f "$ROOT/Assets/AppIcon-1024.png" ]] && command -v iconutil >/dev/null; then
  ICONSET="$DIST/AppIcon.iconset"
  mkdir -p "$ICONSET"
  sips -z 16 16     "$ROOT/Assets/AppIcon-1024.png" --out "$ICONSET/icon_16x16.png" >/dev/null
  sips -z 32 32     "$ROOT/Assets/AppIcon-1024.png" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
  sips -z 32 32     "$ROOT/Assets/AppIcon-1024.png" --out "$ICONSET/icon_32x32.png" >/dev/null
  sips -z 64 64     "$ROOT/Assets/AppIcon-1024.png" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
  sips -z 128 128   "$ROOT/Assets/AppIcon-1024.png" --out "$ICONSET/icon_128x128.png" >/dev/null
  sips -z 256 256   "$ROOT/Assets/AppIcon-1024.png" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
  sips -z 256 256   "$ROOT/Assets/AppIcon-1024.png" --out "$ICONSET/icon_256x256.png" >/dev/null
  sips -z 512 512   "$ROOT/Assets/AppIcon-1024.png" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
  sips -z 512 512   "$ROOT/Assets/AppIcon-1024.png" --out "$ICONSET/icon_512x512.png" >/dev/null
  sips -z 1024 1024 "$ROOT/Assets/AppIcon-1024.png" --out "$ICONSET/icon_512x512@2x.png" >/dev/null
  iconutil -c icns "$ICONSET" -o "$RES_DIR/AppIcon.icns"
  rm -rf "$ICONSET"
else
  cp "$ROOT/Assets/AppIcon-1024.png" "$RES_DIR/AppIcon.png" || true
fi

cp "$ROOT/Assets/MenuBarIcon.png" "$RES_DIR/" 2>/dev/null || true
cp "$ROOT/Assets/MenuBarIcon@2x.png" "$RES_DIR/" 2>/dev/null || true

# The binary is unsigned. Leave it that way on purpose.
# Ad-hoc codesign would still not be notarized; first launch needs right-click > Open.

(cd "$DIST" && zip -qry LotRadio.zip LotRadio.app)
echo "==> Wrote $DIST/LotRadio.zip"
ls -lh "$DIST/LotRadio.zip"
file "$BIN_DIR/LotRadio" || true
