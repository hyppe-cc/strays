#!/bin/bash
# Builds build/Strays.app: signed and sandboxed, the same shape that ships.
#   ./tools/build-app.sh              development build, with its own bundle ID, so the installed app is untouched
#   SANDBOX=0 ./tools/build-app.sh    same, without the sandbox
#   BIN=path SIGN=0 …                 only makes the bundle, around a program that is there already (tools/release.sh)
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${VERSION:-2.0.1}"
BUILD="${BUILD:-1}"
BUNDLE_ID="${BUNDLE_ID:-sh.hyppe.strays.blood.dev}"
SANDBOX="${SANDBOX:-1}"
IDENTITY="${IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development:[^"]*\)".*/\1/p' | head -1)}"
IDENTITY="${IDENTITY:--}"
APP="${APP:-build/Strays.app}"

BIN="${BIN:-}"
if [ -z "$BIN" ]; then
  mkdir -p build
  BIN=build/strays
  blood build -o "$BIN"
fi
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Strays"
cp tools/stray "$APP/Contents/Resources/stray"
chmod 755 "$APP/Contents/Resources/stray"
cp assets/intro-choir.m4a assets/CREDITS.md assets/AppIcon.icns "$APP/Contents/Resources/"
# `stray -a` opens this too, which tells a running app to use its own window.
echo "Asks Strays to open files in its own window. See the stray command beside it." > "$APP/Contents/Resources/in-app"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Strays</string>
  <key>CFBundleDisplayName</key><string>Strays</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>Strays</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>es</string></array>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.photography</string>
  <key>ITSAppUsesNonExemptEncryption</key><false/>
  <key>CFBundleDocumentTypes</key>
  <array>
    <dict>
      <key>CFBundleTypeName</key><string>Image</string>
      <key>CFBundleTypeRole</key><string>Viewer</string>
      <key>LSHandlerRank</key><string>Alternate</string>
      <key>LSItemContentTypes</key><array><string>public.image</string></array>
    </dict>
    <dict>
      <key>CFBundleTypeName</key><string>PDF</string>
      <key>CFBundleTypeRole</key><string>Viewer</string>
      <key>LSHandlerRank</key><string>Alternate</string>
      <key>LSItemContentTypes</key><array><string>com.adobe.pdf</string></array>
    </dict>
    <dict>
      <key>CFBundleTypeName</key><string>Video and sound</string>
      <key>CFBundleTypeRole</key><string>Viewer</string>
      <key>LSHandlerRank</key><string>Alternate</string>
      <key>LSItemContentTypes</key><array><string>public.movie</string><string>public.audio</string></array>
    </dict>
    <dict>
      <key>CFBundleTypeName</key><string>Folder</string>
      <key>CFBundleTypeRole</key><string>Viewer</string>
      <key>LSHandlerRank</key><string>Alternate</string>
      <key>LSItemContentTypes</key><array><string>public.folder</string></array>
    </dict>
  </array>
  <key>NSHumanReadableCopyright</key><string>© 2026</string>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
if [ "${SIGN:-1}" = "0" ]; then echo "Made $APP ($BUNDLE_ID), not signed"; exit 0; fi
if [ "$SANDBOX" = "1" ]; then
  codesign --force --options runtime --sign "$IDENTITY" --entitlements tools/Strays.entitlements "$APP"
else
  codesign --force --sign "$IDENTITY" "$APP"
fi
codesign --verify --strict "$APP"
echo "Built $APP ($BUNDLE_ID, sandbox=$SANDBOX)"
