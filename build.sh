#!/bin/bash
# Builds "build/Link Director.app" and signs it for this Mac.
set -euo pipefail
cd "$(dirname "$0")"

# Use the Command Line Tools unless Xcode is set up and its licence accepted.
if ! swift --version >/dev/null 2>&1; then
  export DEVELOPER_DIR=/Library/Developer/CommandLineTools
fi

swift build -c release

APP="build/Link Director.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/LinkDirector "$APP/Contents/MacOS/LinkDirector"
cp Resources/Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources/Sounds"
cp Resources/Sounds/*.mp3 "$APP/Contents/Resources/Sounds/"
mkdir -p "$APP/Contents/Resources/AppIcons"
cp Resources/AppIcons/*.png "$APP/Contents/Resources/AppIcons/"
if [ -f Resources/AppIcon.icns ]; then
  cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

# Ad-hoc signature: fine on this Mac. Use a Developer ID to share the app.
codesign --force --sign - "$APP"

# Tell Launch Services about the app so it shows up as a browser.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"

echo "Built $APP"
