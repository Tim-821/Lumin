#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LUMIN_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
FLUTTER_DIR="$LUMIN_ROOT/apps/lumin_flutter"
BUILD_DIR="$SCRIPT_DIR/build"
APP_NAME="流明.app"
APP_BUNDLE="$BUILD_DIR/$APP_NAME"
CONTENTS="$APP_BUNDLE/Contents"
RES_DIR="$CONTENTS/Resources"
PLIST="$CONTENTS/Info.plist"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
ICNS_PATH="$BUILD_DIR/AppIcon.icns"

plist_set_string() {
  local key="$1"
  local val="$2"
  if /usr/libexec/PlistBuddy -c "Print :$key" "$PLIST" >/dev/null 2>&1; then
    /usr/libexec/PlistBuddy -c "Set :$key $val" "$PLIST"
  else
    /usr/libexec/PlistBuddy -c "Add :$key string $val" "$PLIST"
  fi
}

echo "[1/5] Building Rust release binary (lumin)..."
(cd "$LUMIN_ROOT" && cargo build --release)

RUST_BIN="$LUMIN_ROOT/target/release/lumin"
if [[ ! -x "$RUST_BIN" ]]; then
  echo "ERROR: Expected Rust release binary at $RUST_BIN" >&2
  exit 1
fi

echo "[2/5] Building Flutter macOS Release (apps/lumin_flutter)..."
(
  cd "$FLUTTER_DIR"
  flutter pub get --offline
  flutter build macos --release
)

RELEASE_PRODUCTS="$FLUTTER_DIR/build/macos/Build/Products/Release"
if [[ -d "$RELEASE_PRODUCTS/lumin_flutter.app" ]]; then
  FLUTTER_APP="$RELEASE_PRODUCTS/lumin_flutter.app"
elif [[ -d "$RELEASE_PRODUCTS/$APP_NAME" ]]; then
  FLUTTER_APP="$RELEASE_PRODUCTS/$APP_NAME"
else
  echo "ERROR: Built Flutter app not found in $RELEASE_PRODUCTS" >&2
  exit 1
fi

echo "[3/5] Rendering Tyndall-effect AppIcon.icns..."
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR" "$ICONSET_DIR"
/usr/bin/swift "$SCRIPT_DIR/make-icon.swift" "$ICONSET_DIR"
/usr/bin/iconutil -c icns "$ICONSET_DIR" -o "$ICNS_PATH"
rm -rf "$ICONSET_DIR"

echo "[4/5] Assembling $APP_NAME from Flutter Release bundle..."
/usr/bin/ditto "$FLUTTER_APP" "$APP_BUNDLE"
mkdir -p "$RES_DIR"

rm -f "$RES_DIR"/*.icns
cp "$ICNS_PATH" "$RES_DIR/AppIcon.icns"
rm -f "$ICNS_PATH"

cp "$RUST_BIN" "$RES_DIR/lumin"
chmod +x "$RES_DIR/lumin"

plist_set_string "CFBundleDisplayName" "流明"
plist_set_string "CFBundleName" "流明"
plist_set_string "CFBundleShortVersionString" "0.3.0"
plist_set_string "CFBundleVersion" "3"
plist_set_string "CFBundleIconFile" "AppIcon"
/usr/libexec/PlistBuddy -c "Delete :CFBundleIconName" "$PLIST" >/dev/null 2>&1 || true

echo "[5/5] Signing & installing to ~/Applications and ~/Desktop..."
/usr/bin/codesign --force --deep --sign - "$APP_BUNDLE"

mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/$APP_NAME"
/usr/bin/ditto "$APP_BUNDLE" "$HOME/Applications/$APP_NAME"

rm -rf "$HOME/Desktop/$APP_NAME"
/usr/bin/ditto "$APP_BUNDLE" "$HOME/Desktop/$APP_NAME"

echo "INSTALLED: $HOME/Applications/$APP_NAME"
echo "INSTALLED: $HOME/Desktop/$APP_NAME"
