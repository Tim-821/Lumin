#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LUMIN_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BUILD_DIR="$SCRIPT_DIR/build"
APP_NAME="流明.app"
APP_BUNDLE="$BUILD_DIR/$APP_NAME"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"

echo "[1/5] Building frontend UI (ui/dist)..."
(cd "$LUMIN_ROOT/ui" && npm run build)

echo "[2/5] Building Rust release binary (lumin)..."
(cd "$LUMIN_ROOT" && cargo build --release)

echo "[3/5] Rendering Tyndall-effect AppIcon.icns..."
rm -rf "$BUILD_DIR"
mkdir -p "$MACOS_DIR" "$RES_DIR/ui" "$ICONSET_DIR"
/usr/bin/swift "$SCRIPT_DIR/make-icon.swift" "$ICONSET_DIR"
/usr/bin/iconutil -c icns "$ICONSET_DIR" -o "$RES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

echo "[4/5] Compiling LuminDesktop.swift..."
/usr/bin/swiftc -O -parse-as-library \
  -framework AppKit \
  -framework WebKit \
  -framework UniformTypeIdentifiers \
  "$SCRIPT_DIR/LuminDesktop.swift" \
  -o "$MACOS_DIR/LuminDesktop"

cp "$LUMIN_ROOT/target/release/lumin" "$RES_DIR/lumin"
chmod +x "$RES_DIR/lumin"
rsync -a --exclude='.DS_Store' "$LUMIN_ROOT/ui/dist/" "$RES_DIR/ui/"

cat > "$CONTENTS/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleDisplayName</key>
  <string>流明</string>
  <key>CFBundleExecutable</key>
  <string>LuminDesktop</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.tim.lumin</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>流明</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>0.2.0</string>
  <key>CFBundleVersion</key>
  <string>2</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSAppTransportSecurity</key>
  <dict>
    <key>NSAllowsLocalNetworking</key>
    <true/>
  </dict>
</dict>
</plist>
EOF

echo "[5/5] Signing & installing to ~/Applications and ~/Desktop..."
/usr/bin/codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/$APP_NAME"
cp -R "$APP_BUNDLE" "$HOME/Applications/$APP_NAME"

rm -rf "$HOME/Desktop/$APP_NAME"
cp -R "$APP_BUNDLE" "$HOME/Desktop/$APP_NAME"

echo "INSTALLED: $HOME/Applications/$APP_NAME"
echo "INSTALLED: $HOME/Desktop/$APP_NAME"
