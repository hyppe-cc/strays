#!/bin/bash
# Makes what people get, from the last commit and without the test switches.
#   ./tools/release.sh check           signed for this Mac only, with a bundle ID of its own: to try a release
#   ./tools/release.sh direct          Developer ID, notarized by Apple, zipped, with its Homebrew cask
#   ./tools/release.sh store           package for the Mac App Store
#   UPLOAD=1 ./tools/release.sh store  also has App Store Connect check it, and uploads it
#   UNIVERSAL=1 …                      adds Intel. That half has never run on a Mac: try it on one before it ships
# Nothing is published here except by UPLOAD=1. Settings are read from release.env, see tools/release.env.example.
set -euo pipefail
cd "$(dirname "$0")/.."
WAY="${1:-}"
case "$WAY" in check|direct|store) ;; *) sed -n '2,8p' "$0"; exit 2 ;; esac
[ -z "$(git status --porcelain)" ] || { echo "Commit first: a release is made from the last commit."; exit 1; }
# shellcheck disable=SC1091
[ -f release.env ] && source release.env
VERSION="${VERSION:-$(sed -n 's/^ *version: "\(.*\)"/\1/p' package.blood)}"
BUILD="${BUILD:-10}"  # 1.3 was 5, and App Store Connect wants a higher one each time
TEAM_ID="${TEAM_ID:-4L3BNUJJZJ}"
BUNDLE_ID=sh.hyppe.strays
[ "$WAY" = check ] && BUNDLE_ID=sh.hyppe.strays.blood.check

has_identity() { security find-identity -v | grep -qF "\"$1\"" || { echo "This certificate is not in the keychain: $1"; exit 1; }; }
case "$WAY" in
  direct)
    IDENTITY="${IDENTITY:-$(security find-identity -v -p codesigning | sed -n "s/.*\"\(Developer ID Application:.*($TEAM_ID)\)\".*/\1/p" | head -1)}"
    has_identity "${IDENTITY:-Developer ID Application ($TEAM_ID)}"
    NOTARY_PROFILE="${NOTARY_PROFILE:-strays-notary}"
    xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1 || {
      echo "Notarizing needs a password once: xcrun notarytool store-credentials $NOTARY_PROFILE --team-id $TEAM_ID"; exit 1; } ;;
  store)
    : "${APP_CERT:?set it in release.env, see tools/release.env.example}" "${INSTALLER_CERT:?set it in release.env}" "${PROFILE:?set it in release.env}"
    has_identity "$APP_CERT"; has_identity "$INSTALLER_CERT"
    [ -f "$PROFILE" ] || { echo "No profile at $PROFILE"; exit 1; } ;;
  check)
    IDENTITY="${IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development:[^"]*\)".*/\1/p' | head -1)}"
    IDENTITY="${IDENTITY:--}" ;;
esac

ROOT="$PWD" OUT="$PWD/build/release/$WAY" SRC="$PWD/build/release/src"
rm -rf "$OUT" "$SRC"
mkdir -p "$OUT" "$SRC"
APP="$OUT/Strays.app"

echo "▸ Strays $VERSION ($BUILD) from $(git rev-parse --short HEAD)"
git archive HEAD | tar -x -C "$SRC"
cd "$SRC"
sed -i '' 's/^pub const DEV: bool = true$/pub const DEV: bool = false/' dev/script.blood
sed -i '' 's/test_switch("STRAYS_[A-Z]*")/test_switch("")/g' main.blood
sed -i '' 's/c_flags: \[/c_flags: ["-DSTRAYS_RELEASE", /' package.blood
grep -q '^pub const DEV: bool = false$' dev/script.blood && grep -q 'STRAYS_RELEASE' package.blood || { echo "The test switches are still in."; exit 1; }
blood build -o "$OUT/arm64"
if [ "${UNIVERSAL:-0}" = 1 ]; then
  # Without --lto full the Intel build of Blood 0.0.23 stops in the assembler.
  blood build --target x86_64-apple-macos15.0 --lto full -o "$OUT/x86_64"
  lipo -create "$OUT/arm64" "$OUT/x86_64" -output "$OUT/strays"
else
  cp "$OUT/arm64" "$OUT/strays"
fi
if strings -a "$OUT/strays" | grep -E 'STRAYS_(SCRIPT|ROOTS|HOME|MAC|TRASH|SUPPORT|HERE|CALM|DOTS)|CGWindowListCreateImage'; then echo "Test code is still in the program."; exit 1; fi
# Apple allows nothing outside the sandbox in its store, so what is there has no terminal and no plugins.
TERMINAL=1; [ "$WAY" = store ] && TERMINAL=0
ARCHS=arm64; [ "${UNIVERSAL:-0}" = 1 ] && ARCHS="arm64 x86_64"
TERMINAL="$TERMINAL" ARCHS="$ARCHS" BIN="$OUT/strays" APP="$APP" SIGN=0 VERSION="$VERSION" BUILD="$BUILD" BUNDLE_ID="$BUNDLE_ID" ./tools/build-app.sh
cd "$ROOT"
rm -f "$OUT/arm64" "$OUT/x86_64" "$OUT/strays"
rm -rf "$SRC"

HELPER="$APP/Contents/XPCServices/StraysTerminal.xpc"
if [ "$WAY" = store ]; then
  [ ! -e "$APP/Contents/XPCServices" ] || { echo "The helper is in the bundle, and Apple would refuse it."; exit 1; }
  cp "$PROFILE" "$APP/Contents/embedded.provisionprofile"
  xattr -cr "$APP"  # Apple refuses files marked as downloaded, and the profile was
  cp tools/Strays.entitlements "$OUT/store.entitlements"
  /usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $TEAM_ID.$BUNDLE_ID" \
    -c "Add :com.apple.developer.team-identifier string $TEAM_ID" "$OUT/store.entitlements"
  codesign --force --options runtime --timestamp --entitlements "$OUT/store.entitlements" --sign "$APP_CERT" "$APP"
  codesign --verify --deep --strict "$APP"
  PKG="$OUT/Strays-$VERSION-$BUILD.pkg"
  productbuild --component "$APP" /Applications --sign "$INSTALLER_CERT" "$PKG"
  pkgutil --check-signature "$PKG" | head -3
  if [ "${UPLOAD:-0}" = 1 ]; then
    : "${API_KEY_ID:?set API_KEY_ID in release.env}" "${API_ISSUER:?set API_ISSUER in release.env}"
    xcrun altool --validate-app -f "$PKG" -t macos --apiKey "$API_KEY_ID" --apiIssuer "$API_ISSUER"
    xcrun altool --upload-app -f "$PKG" -t macos --apiKey "$API_KEY_ID" --apiIssuer "$API_ISSUER"
  fi
  echo "Built $PKG"
  exit 0
fi

STAMP=--timestamp
[ "$WAY" = check ] && STAMP=--timestamp=none
for program in "$HELPER"/Contents/Resources/plugins/*/*; do
  [ -x "$program" ] && codesign --force --options runtime $STAMP --sign "$IDENTITY" "$program"
done
codesign --force --options runtime $STAMP --sign "$IDENTITY" "$HELPER"
codesign --force --options runtime $STAMP --entitlements tools/Strays.entitlements --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict "$APP"
if [ "$WAY" = check ]; then echo "Built $APP ($(lipo -archs "$APP/Contents/MacOS/Strays"))"; exit 0; fi

echo "▸ Notarizing"
ditto -c -k --keepParent "$APP" "$OUT/upload.zip"
xcrun notarytool submit "$OUT/upload.zip" --keychain-profile "$NOTARY_PROFILE" --wait
rm "$OUT/upload.zip"
xcrun stapler staple "$APP"
spctl --assess --type execute --verbose=2 "$APP"
ZIP="$OUT/Strays-$VERSION.zip"
ditto -c -k --keepParent "$APP" "$ZIP"
SUM="$(shasum -a 256 "$ZIP" | cut -d' ' -f1)"
ARCH='s/@ARCH@/  depends_on arch: :arm64/'
[ "${UNIVERSAL:-0}" = 1 ] && ARCH='/@ARCH@/d'
sed -e "s/@VERSION@/$VERSION/" -e "s/@SHA256@/$SUM/" -e "$ARCH" tools/strays.rb.in > "$OUT/strays.rb"
echo "Built $ZIP and $OUT/strays.rb"
echo "To publish: a GitHub release v$VERSION in hyppe-cc/strays with the zip, then the cask."
