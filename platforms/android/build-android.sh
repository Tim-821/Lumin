#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LUMIN_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SDK="$HOME/Library/Android/sdk"
BT="$SDK/build-tools/34.0.0"
PLATFORM="$SDK/platforms/android-34/android.jar"
NDK_BIN="$SDK/ndk/28.2.13676358/toolchains/llvm/prebuilt/darwin-x86_64/bin"
JAVA_HOME="/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"
export PATH="$JAVA_HOME/bin:$BT:$PATH"

BUILD="$SCRIPT_DIR/build"
APK_OUT="$SCRIPT_DIR/流明.apk"

echo "[1/5] Cross-compiling Rust lumin for aarch64-linux-android..."
CC_aarch64_linux_android="$NDK_BIN/aarch64-linux-android26-clang" \
AR_aarch64_linux_android="$NDK_BIN/llvm-ar" \
CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$NDK_BIN/aarch64-linux-android26-clang" \
  cargo build --manifest-path "$LUMIN_ROOT/Cargo.toml" --release --target aarch64-linux-android

RUST_BIN="$LUMIN_ROOT/target/aarch64-linux-android/release/lumin"
file "$RUST_BIN"

echo "[2/5] Preparing UI assets & Tyndall-effect launcher icon..."
rm -rf "$BUILD"
mkdir -p "$BUILD/gen" "$BUILD/obj" "$BUILD/dex" "$BUILD/res/mipmap-xxxhdpi" "$BUILD/assets/ui" "$BUILD/lib/arm64-v8a"
rsync -a --exclude='.DS_Store' "$LUMIN_ROOT/ui/dist/" "$BUILD/assets/ui/"
/usr/bin/swift "$LUMIN_ROOT/platforms/macos/make-icon.swift" --png "$BUILD/res/mipmap-xxxhdpi/ic_launcher.png" 192
cp "$RUST_BIN" "$BUILD/lib/arm64-v8a/liblumin.so"

echo "[3/5] Compiling resources & Java -> DEX..."
"$BT/aapt2" compile --dir "$BUILD/res" -o "$BUILD/res.zip"
"$BT/aapt2" link \
  -I "$PLATFORM" \
  --manifest "$SCRIPT_DIR/AndroidManifest.xml" \
  -A "$BUILD/assets" \
  --java "$BUILD/gen" \
  -o "$BUILD/unaligned.apk" \
  "$BUILD/res.zip"

javac -source 11 -target 11 \
  -classpath "$PLATFORM" \
  -d "$BUILD/obj" \
  "$BUILD/gen/com/tim/lumin/R.java" \
  "$SCRIPT_DIR/src/com/tim/lumin/MainActivity.java"

"$BT/d8" --min-api 26 --output "$BUILD/dex" $(find "$BUILD/obj" -name '*.class')

echo "[4/5] Injecting classes.dex & liblumin.so..."
(cd "$BUILD/dex" && zip -q "$BUILD/unaligned.apk" classes.dex)
(cd "$BUILD" && zip -q -0 "$BUILD/unaligned.apk" lib/arm64-v8a/liblumin.so)

echo "[5/5] Aligning & signing 流明.apk..."
"$BT/zipalign" -f 4 "$BUILD/unaligned.apk" "$BUILD/aligned.apk"

KEYSTORE="$SCRIPT_DIR/debug.keystore"
if [ ! -f "$KEYSTORE" ]; then
  keytool -genkeypair -v \
    -keystore "$KEYSTORE" \
    -storepass android -keypass android \
    -alias androiddebugkey \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Lumin,O=Personal,C=CN" >/dev/null 2>&1
fi

"$BT/apksigner" sign \
  --ks "$KEYSTORE" \
  --ks-pass pass:android \
  --key-pass pass:android \
  --out "$APK_OUT" \
  "$BUILD/aligned.apk"

cp "$APK_OUT" "$HOME/Desktop/流明.apk"
echo "BUILT: $APK_OUT ($(ls -lh "$APK_OUT" | awk '{print $5}'))"
echo "COPIED: $HOME/Desktop/流明.apk"
