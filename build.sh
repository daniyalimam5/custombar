#!/bin/zsh
# Builds "Touch Bar Ticker.app" into ./build for this Mac (Intel or Apple silicon).
set -euo pipefail
cd "$(dirname "$0")"

NAME="Touch Bar Ticker"
APP="build/$NAME.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>io.github.daniyalimam5.touchbar-ticker</string>
  <key>CFBundleName</key><string>Touch Bar Ticker</string>
  <key>CFBundleExecutable</key><string>TouchBarTicker</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSUIElement</key><true/>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
</dict>
</plist>
PLIST

swiftc -O -target "$(uname -m)-apple-macosx13.0" Sources/*.swift -o "$APP/Contents/MacOS/TouchBarTicker"
codesign --force --sign - "$APP" 2>/dev/null
echo "Built $PWD/$APP"
