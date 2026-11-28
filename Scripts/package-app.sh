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

echo "==> Building universal LotRadio (arm64 + x86_64)"
swift build -c release --triple arm64-apple-macosx14.0 --product LotRadio
swift build -c release --triple x86_64-apple-macosx14.0 --product LotRadio
ARM="$(swift build -c release --triple arm64-apple-macosx14.0 --show-bin-path)/LotRadio"
X64="$(swift build -c release --triple x86_64-apple-macosx14.0 --show-bin-path)/LotRadio"
lipo -create "$ARM" "$X64" -output "$BIN_DIR/LotRadio"
chmod +x "$BIN_DIR/LotRadio"
LIPO_INFO="$(lipo -info "$BIN_DIR/LotRadio")"
echo "$LIPO_INFO"
echo "$LIPO_INFO" | grep -q arm64
echo "$LIPO_INFO" | grep -q x86_64
echo "$LIPO_INFO" | grep -q "are:"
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
