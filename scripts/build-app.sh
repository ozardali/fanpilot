#!/bin/sh
# SIGN_ID="Developer ID Application: Name (TEAMID)" signs with hardened runtime.
# Without it the app is ad-hoc signed, and macOS will not run the fan helper.
set -eu
cd "$(dirname "$0")/.."

swift build -c release --product FanPilot
swift build -c release --product fanpilot-helper
BIN=$(swift build -c release --show-bin-path)

APP=build/FanPilot.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Library/LaunchDaemons"
cp "$BIN/FanPilot" "$APP/Contents/MacOS/FanPilot"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp "$BIN/fanpilot-helper" "$APP/Contents/MacOS/fanpilot-helper"

cat > "$APP/Contents/Library/LaunchDaemons/io.github.fanpilot.helper.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>io.github.fanpilot.helper</string>
    <key>BundleProgram</key><string>Contents/MacOS/fanpilot-helper</string>
    <key>MachServices</key><dict><key>io.github.fanpilot.helper</key><true/></dict>
    <key>AssociatedBundleIdentifiers</key><array><string>io.github.fanpilot</string></array>
</dict>
</plist>
PLIST

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>FanPilot</string>
    <key>CFBundleIdentifier</key><string>io.github.fanpilot</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleExecutable</key><string>FanPilot</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.2.1</string>
    <key>CFBundleVersion</key><string>3</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

SIGN="${SIGN_ID:--}"
FLAGS=""
[ "$SIGN" = "-" ] || FLAGS="--options runtime --timestamp"
codesign --force $FLAGS --identifier io.github.fanpilot.helper --sign "$SIGN" "$APP/Contents/MacOS/fanpilot-helper"
codesign --force $FLAGS --sign "$SIGN" "$APP"
codesign --verify --strict "$APP"
echo "Built $APP"
