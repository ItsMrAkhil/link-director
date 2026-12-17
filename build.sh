#!/bin/bash
# Builds "build/Link Director.app" and signs it for this Mac.
# APPSTORE=1 builds the Mac App Store version into "build/AppStore/Link Director.app" instead,
# unsigned: Tools/build-appstore.sh signs and packs it.
set -euo pipefail
cd "$(dirname "$0")"

# Use the Command Line Tools unless Xcode is set up and its licence accepted.
if ! swift --version >/dev/null 2>&1; then
  export DEVELOPER_DIR=/Library/Developer/CommandLineTools
fi

if [ "${APPSTORE:-}" = 1 ]; then
  # Its own build folder, so switching between the two builds doesn't rebuild everything.
  swift build -c release -Xswiftc -DAPPSTORE --scratch-path .build-appstore
  BIN=.build-appstore/release/LinkDirector
  APP="build/AppStore/Link Director.app"
else
  swift build -c release
  BIN=.build/release/LinkDirector
  APP="build/Link Director.app"
fi
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/LinkDirector"
cp Resources/Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources/Sounds"
cp Resources/Sounds/*.mp3 "$APP/Contents/Resources/Sounds/"
mkdir -p "$APP/Contents/Resources/AppIcons"
cp Resources/AppIcons/*.png "$APP/Contents/Resources/AppIcons/"
if [ -f Resources/AppIcon.icns ]; then
  cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

if [ "${APPSTORE:-}" = 1 ]; then
  echo "Built $APP (not signed yet)"
  exit 0
fi
# The support link's icon: the App Store build has no support link.
mkdir -p "$APP/Contents/Resources/Support"
cp Resources/Support/*.png "$APP/Contents/Resources/Support/"

# Ad-hoc signature: fine on this Mac. Use a Developer ID to share the app.
codesign --force --sign - "$APP"

# Tell Launch Services about the app so it shows up as a browser.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"

echo "Built $APP"
