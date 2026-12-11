#!/bin/bash
# Build Vane.app — SwiftPM binary -> app bundle -> ad-hoc codesign
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-debug}"
# Universal binary: Apple Silicon + Intel in one executable.
swift build -c "$CONFIG" --arch arm64 --arch x86_64
case "$CONFIG" in
  debug) CAP=Debug ;;
  release) CAP=Release ;;
  *) CAP="$CONFIG" ;;
esac
if [ -f ".build/apple/Products/$CAP/Vane" ]; then
  BIN=".build/apple/Products/$CAP/Vane"
else
  BIN=".build/$CONFIG/Vane"
fi
APP="dist/Vane.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Vane"

# Icon: render the iconset from the vane mark, compile to .icns
"$BIN" --icon >/dev/null 2>&1 || true
if [ -d "drafts/icon/Vane.iconset" ]; then
  iconutil -c icns "drafts/icon/Vane.iconset" -o "drafts/icon/Vane.icns" \
    && cp "drafts/icon/Vane.icns" "$APP/Contents/Resources/Vane.icns"
fi

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>Vane</string>
  <key>CFBundleIdentifier</key><string>local.vane</string>
  <key>CFBundleName</key><string>Vane</string>
  <key>CFBundleDisplayName</key><string>Vane</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleIconFile</key><string>Vane</string>
  <key>CFBundleShortVersionString</key><string>0.1.2</string>
  <key>CFBundleVersion</key><string>3</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | grep -o '"Apple Development[^"]*"' | head -1 | tr -d '"' || true)
if [ -n "${VANE_SIGN_IDENTITY:-}" ]; then
  codesign --force --sign "$VANE_SIGN_IDENTITY" "$APP"
  echo "SIGNED with $VANE_SIGN_IDENTITY"
elif [ -n "$IDENTITY" ]; then
  codesign --force --sign "$IDENTITY" "$APP"
  echo "SIGNED with $IDENTITY"
else
  codesign --force --sign - "$APP" 2>/dev/null || echo "codesign: skipped (ad-hoc not available)"
fi
echo "BUILT $APP"
