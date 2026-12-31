#!/bin/zsh
# Xcode olmadan (yalnızca Command Line Tools ile) evrensel .app derler.
# Kullanım:  ./build.sh      → dist/Yaka Kartı Üretici.app
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Yaka Kartı Üretici"
EXE="YakaKarti"
BUNDLE_ID="com.yakakarti.app"
MIN_OS="13.0"
SRC=(YakaKarti/*.swift)
BUILD=build
APP="dist/$APP_NAME.app"

rm -rf "$BUILD" "$APP"
mkdir -p "$BUILD" "$APP/Contents/MacOS" "$APP/Contents/Resources"

PIDS=()
for ARCH in arm64 x86_64; do
  echo "→ $ARCH derleniyor…"
  swiftc -O -swift-version 5 -parse-as-library \
    -target "$ARCH-apple-macos$MIN_OS" \
    -module-name "$EXE" \
    -o "$BUILD/$EXE-$ARCH" "${SRC[@]}" &
  PIDS+=($!)
done
# İki mimari aynı anda derlenir; biri başarısız olursa betik durur.
for PID in "${PIDS[@]}"; do wait "$PID"; done
lipo -create -output "$APP/Contents/MacOS/$EXE" "$BUILD/$EXE-arm64" "$BUILD/$EXE-x86_64"

sed -e "s/\$(EXECUTABLE_NAME)/$EXE/" \
    -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/$BUNDLE_ID/" \
    -e "s/\$(MACOSX_DEPLOYMENT_TARGET)/$MIN_OS/" \
    YakaKarti/Info.plist > "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
cp -R YakaKarti/tr.lproj "$APP/Contents/Resources/"
[[ -f YakaKarti/AppIcon.icns ]] && cp YakaKarti/AppIcon.icns "$APP/Contents/Resources/"

codesign --force --deep --sign - "$APP"
echo "✓ Hazır: $APP"
lipo -archs "$APP/Contents/MacOS/$EXE"
