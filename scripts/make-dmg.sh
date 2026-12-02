#!/bin/sh
# Optional:
#   SIGN_ID="Developer ID Application: Name (TEAMID)"  sign the app and DMG
#   NOTARY_PROFILE=fanpilot                             also notarize and staple
#     (create the profile once with: xcrun notarytool store-credentials fanpilot)
set -eu
cd "$(dirname "$0")/.."

./scripts/build-app.sh
APP=build/FanPilot.app
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
DMG="build/FanPilot-$VERSION.dmg"

STAGE=$(mktemp -d)
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -volname "FanPilot" -srcfolder "$STAGE" -format UDZO -quiet "$DMG"
rm -rf "$STAGE"

if [ -n "${SIGN_ID:-}" ]; then
    codesign --force --timestamp --sign "$SIGN_ID" "$DMG"
fi

if [ -n "${NOTARY_PROFILE:-}" ]; then
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
    spctl --assess --type open --context context:primary-signature --verbose=2 "$DMG"
fi

echo "Built $DMG"
