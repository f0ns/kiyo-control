#!/bin/sh
# Builds KiyoControl.app (release) into ./build. The bundle is needed for the camera permission prompt.
set -e
# The Command Line Tools SDK lags behind macOS; prefer Xcode when present.
if [ -d /Applications/Xcode.app ]; then
    export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
elif [ -z "${SDKROOT:-}" ] && [ ! -f /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib ] \
     && [ -d /Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk ]; then
    # macOS 27 Command Line Tools omit libSwiftUIMacros.dylib needed by MacOSX27.sdk's @State macro.
    export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
fi
cd "$(dirname "$0")/.."


swift build -c release --product KiyoControl
swift build -c release --product kiyoctl
APP=build/KiyoControl.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/KiyoControl .build/release/kiyoctl "$APP/Contents/MacOS/"  # kiyoctl: MCP server for AI assistants
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>KiyoControl</string>
    <key>CFBundleIdentifier</key><string>io.github.kiyocontrol</string>
    <key>CFBundleName</key><string>Kiyo Control</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.9.0</string>
    <key>CFBundleVersion</key><string>9</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSCameraUsageDescription</key><string>Shows a live preview so you can judge settings before saving them.</string>
</dict>
</plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $APP"
