#!/bin/bash
#
# Builds BreakBird.app from the Swift sources in ./Sources.
# Requires Xcode Command Line Tools:  xcode-select --install
#
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="BreakBird"
BUNDLE_ID="com.local.breakbird"
MIN_MACOS="13.0"
APP="${APP_NAME}.app"

echo "==> Checking toolchain"
if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "swiftc not found. Install the Xcode Command Line Tools with:"
  echo "    xcode-select --install"
  exit 1
fi
SDK="$(xcrun --show-sdk-path --sdk macosx)"

echo "==> Cleaning"
rm -rf "$APP" build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build

echo "==> Compiling (universal: arm64 + x86_64)"
ARCHS=()
for arch in arm64 x86_64; do
  if swiftc -O -sdk "$SDK" -target "${arch}-apple-macosx${MIN_MACOS}" \
       -o "build/${APP_NAME}-${arch}" Sources/*.swift 2>"build/${arch}.log"; then
    ARCHS+=("build/${APP_NAME}-${arch}")
    echo "    built ${arch}"
  else
    echo "    skipped ${arch} (see build/${arch}.log)"
  fi
done

if [ ${#ARCHS[@]} -eq 0 ]; then
  echo "Build failed for every architecture. Compiler output:"
  cat build/*.log
  exit 1
fi

if [ ${#ARCHS[@]} -gt 1 ]; then
  lipo -create -output "$APP/Contents/MacOS/${APP_NAME}" "${ARCHS[@]}"
else
  cp "${ARCHS[0]}" "$APP/Contents/MacOS/${APP_NAME}"
fi
chmod +x "$APP/Contents/MacOS/${APP_NAME}"

echo "==> Writing Info.plist"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>              <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>       <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>        <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>        <string>${BUNDLE_ID}</string>
    <key>CFBundlePackageType</key>       <string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key>           <string>1</string>
    <key>CFBundleIconFile</key>          <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>    <string>${MIN_MACOS}</string>
    <key>LSUIElement</key>               <true/>
    <key>NSHighResolutionCapable</key>   <true/>
    <key>NSPrincipalClass</key>          <string>NSApplication</string>
    <key>NSHumanReadableCopyright</key>  <string>BreakBird</string>
</dict>
</plist>
PLIST

echo "==> Building icon"
if [ -f icon.png ]; then
  ICONSET="build/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for pair in "16 16x16" "32 16x16@2x" "32 32x32" "64 32x32@2x" \
              "128 128x128" "256 128x128@2x" "256 256x256" "512 256x256@2x" \
              "512 512x512" "1024 512x512@2x"; do
    set -- $pair
    sips -z "$1" "$1" icon.png --out "$ICONSET/icon_$2.png" >/dev/null 2>&1
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
else
  echo "    icon.png missing — building without an icon"
fi

echo "==> Signing (ad-hoc)"
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 \
  || echo "    ad-hoc signing failed (harmless, the app still runs)"

echo
echo "Built ./$APP"
echo
echo "Run it:      open ./$APP"
echo "Install it:  mv ./$APP /Applications/    (do this before enabling Launch at login)"
